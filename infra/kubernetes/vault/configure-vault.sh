#!/usr/bin/env bash
# Idempotent Vault setup: audit, K8s auth, policies, DB engine, dynamic roles.
# Usage: VAULT_TOKEN=<admin token> ./configure-vault.sh
set -euo pipefail

VAULT_NS="hcp-vault"
VAULT_POD="vault-0"
APP_NS="payments-cde"

VAULT_TOKEN="${VAULT_TOKEN:?export VAULT_TOKEN (root or admin token) before running}"

# Bootstrap DB admin creds from the K8s Secret (never stored in Git history of Vault config)
PG_USER=$(kubectl get secret postgres-admin -n "$APP_NS" -o jsonpath='{.data.POSTGRES_USER}' | base64 -d)
PG_PASS=$(kubectl get secret postgres-admin -n "$APP_NS" -o jsonpath='{.data.POSTGRES_PASSWORD}' | base64 -d)

kubectl exec -i -n "$VAULT_NS" "$VAULT_POD" -- env VAULT_TOKEN="$VAULT_TOKEN" sh -s "$PG_USER" "$PG_PASS" <<'EOF'
set -eu
PG_USER="$1"
PG_PASS="$2"

# 1. Audit logging
vault audit list | grep -q "^file/" || vault audit enable file file_path=/vault/file/audit.log

# 2. Kubernetes auth
vault auth list | grep -q "^kubernetes/" || vault auth enable kubernetes
vault write auth/kubernetes/config \
    kubernetes_host="https://${KUBERNETES_PORT_443_TCP_ADDR}:443" \
    kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt

# 3. Least-privilege policies + 4. SA -> role bindings
for r in payments ledger; do
vault policy write ${r}-policy - <<POLICY
path "database/creds/${r}-role" {
  capabilities = ["read"]
}
POLICY

vault write auth/kubernetes/role/${r}-role \
    bound_service_account_names=${r}-service \
    bound_service_account_namespaces=payments-cde \
    policies=${r}-policy \
    ttl=1h
done

# 5. DB secrets engine. Config + rotate-root run ONCE: after rotation the
#    bootstrap password in the K8s Secret is stale, so re-running would fail.
vault secrets list | grep -q "^database/" || vault secrets enable database
if vault read database/config/postgresql >/dev/null 2>&1; then
  echo "database/config/postgresql exists, skipping config and rotate-root"
else
  vault write database/config/postgresql \
      plugin_name=postgresql-database-plugin \
      allowed_roles="payments-role,ledger-role" \
      connection_url="postgresql://{{username}}:{{password}}@postgres.payments-cde.svc.cluster.local:5432/postgres?sslmode=disable" \
      username="${PG_USER}" \
      password="${PG_PASS}"
  vault write -force database/rotate-root/postgresql
fi

# 6. Dynamic roles. SET ROLE makes every dynamic user act as the group role,
#    so tables are owned by <svc>_app and survive credential rotation.
for r in payments ledger; do
vault write database/roles/${r}-role \
    db_name=postgresql \
    creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}' INHERIT; GRANT ${r}_app TO \"{{name}}\"; ALTER ROLE \"{{name}}\" SET ROLE ${r}_app;" \
    revocation_statements="REASSIGN OWNED BY \"{{name}}\" TO postgres; DROP OWNED BY \"{{name}}\"; DROP ROLE IF EXISTS \"{{name}}\";" \
    default_ttl="1h" \
    max_ttl="24h"
done
echo "Vault configuration complete."
EOF
