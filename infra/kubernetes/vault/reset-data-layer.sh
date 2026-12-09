#!/usr/bin/env bash
# DESTRUCTIVE: wipes Postgres data and the Vault database engine, then rebuilds both.
# Keeps: cluster, Vault (stays unsealed), K8s auth, netpols, ingress.
# Usage: VAULT_TOKEN=<admin token> ./reset-data-layer.sh [--yes]
set -euo pipefail

APP_NS="payments-cde"
VAULT_NS="hcp-vault"
VAULT_POD="vault-0"
HERE="$(cd "$(dirname "$0")" && pwd)"
PG_DIR="$HERE/../postgres"
VAULT_TOKEN="${VAULT_TOKEN:?export VAULT_TOKEN before running}"

vexec() { kubectl exec -n "$VAULT_NS" "$VAULT_POD" -- env VAULT_TOKEN="$VAULT_TOKEN" vault "$@"; }

if [ "${1:-}" != "--yes" ]; then
  read -r -p "This deletes ALL Postgres data in $APP_NS and resets Vault's database engine. Continue? [y/N] " a
  [ "$a" = "y" ] || { echo "aborted"; exit 1; }
fi

echo "[1/6] scaling apps to 0"
kubectl -n "$APP_NS" scale deploy/payments-service deploy/ledger-service --replicas=0

echo "[2/6] deleting postgres StatefulSet and PVC"
kubectl -n "$APP_NS" delete sts/postgres --wait=true --ignore-not-found
kubectl -n "$APP_NS" delete pvc/data-postgres-0 --wait=true --ignore-not-found

echo "[3/6] clearing Vault database engine (leases first, errors ignored: DB is gone)"
vexec lease revoke -force -prefix database/ || true
vexec secrets disable database || true

echo "[4/6] recreating postgres (fresh initdb runs postgres-init ConfigMap)"
kubectl -n "$APP_NS" delete secret postgres-admin --ignore-not-found
kubectl -n "$APP_NS" create secret generic postgres-admin \
  --from-literal=POSTGRES_USER=postgres \
  --from-literal=POSTGRES_PASSWORD="$(openssl rand -base64 24)"
kubectl apply -f "$PG_DIR/"
kubectl -n "$APP_NS" rollout status sts/postgres --timeout=240s

echo "[5/6] configuring Vault"
"$HERE/configure-vault.sh"

echo "[6/6] scaling apps back up"
kubectl -n "$APP_NS" scale deploy/payments-service deploy/ledger-service --replicas=1
kubectl -n "$APP_NS" rollout status deploy/payments-service deploy/ledger-service --timeout=300s
echo "Done. Submit a payment, then: kubectl exec -n $APP_NS postgres-0 -- psql -U postgres -d payments -c '\\dt'"
