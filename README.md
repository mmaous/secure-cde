# DevSecOps Payments Platform

A zero-trust payments platform built to figure out what real banking-grade DevSecOps looks like when you actually have to run it yourself—no enterprise licenses, no hand-waving.

## What's Going On Here?

Instead of just checking compliance boxes on paper, this repo simulates a regulated Cardholder Data Environment (PCI-DSS v4.0.1 & DORA) from the ground up:

- **The Apps**: A lightweight React frontend talking to two Spring Boot microservices (`payments-service` and `ledger-service`) with a PostgreSQL backend. Nothing fancy, just enough business logic to process transactions and mask credit card numbers properly.
- **Cluster Hardening**: Running on a multi-node Kubernetes cluster with `etcd` encryption at rest, API server audit trails logging metadata (no credential leaks), and Pod Security Standards keeping containers out of root privileges.
- **Zero-Trust Pipeline**: Pull-based GitOps (Argo CD), keyless image signing via Cosign + GitHub OIDC, dynamic short-lived database credentials via HashiCorp Vault, and Kyverno admission policies blocking anything unsigned or misconfigured.
- **Proof Over Promises**: Every control in the threat model has a corresponding screenshot, audit log, or test script saved in `evidence/`. If a policy claims to drop unauthorized traffic or block an unsigned image, there's proof of it breaking right beside it.

> **Note**: This is an architectural lab using synthetic test card numbers and dummy credentials. Not a real bank, not certified, just good engineering.

---

## Overall Approach

```mermaid
flowchart TB
    subgraph DEV["1. Developer & CI Supply Chain (GitHub Actions)"]
        direction LR
        D["Signed Commit<br/>(git commit -S)"] --> G["Security Gates<br/>Gitleaks + Trivy IaC/SCA + SonarQube"]
        G --> B["Multi-Arch Build<br/>Pinned @sha256 Base Images"]
        B --> S["Cosign Keyless Sign (OIDC)<br/>+ CycloneDX SBOM Attestation"]
        S --> R[("GHCR Registry")]
        S --> U["update-gitops Job<br/>(make bump-digest -> [skip ci])"]
    end

    subgraph GITOPS["2. GitOps & Admission Control"]
        direction LR
        U -->|"Writes @sha256 digest"| GIT[("Git Repo<br/>infra/kubernetes/ + policies/")]
        GIT -->|"Pull-based sync (sync-wave)"| ARGO["Argo CD<br/>(AppProject: payments-platform)"]
        ARGO --> KYV["Kyverno Admission<br/>Verify Cosign OIDC + Block :latest<br/>+ PSS Restricted + Least-Priv RBAC"]
    end

    subgraph CLUSTER["3. Hardened 3-Node Kubeadm Cluster (etcd Encryption + Audit Logs)"]
        direction TB
        subgraph EDGE["Namespace: edge"]
            ING["ingress-nginx<br/>(cert-manager Internal CA TLS)"] --> FE["frontend<br/>(React + Nginx Security Headers)"]
        end

        subgraph CDE["Namespace: payments-cde (Default-Deny NetworkPolicy + PSS Restricted)"]
            PAY["payments-service<br/>(Spring Boot)"]
            LED["ledger-service<br/>(Spring Boot)"]
            PG[("PostgreSQL")]
            PAY --> PG
            LED --> PG
        end

        subgraph VAULT["Namespace: hcp-vault"]
            V["HashiCorp Vault<br/>(K8s Auth + Audit Log)"]
        end

        FE -->|"/api/payments"| PAY
        V -.->|"Agent Sidecar:<br/>Dynamic 1h DB Creds"| PAY
        V -.->|"Agent Sidecar:<br/>Dynamic 1h DB Creds"| LED
    end

    KYV -->|"Admits only signed, pinned pods"| CLUSTER
```

---

## Flaw-to-Control Matrix

| Risk / Flaw | Control Implemented | Where It Lives | Proof |
| :--- | :--- | :--- | :--- |
| **Leaked secrets or IaC misconfigs** | Gitleaks secret scan + Trivy `config` scan on every PR/push | [security.yaml](.github/workflows/security.yaml), [.trivyignore.yaml](.trivyignore.yaml) | [evidence/day-2](evidence/day-2) |
| **Tampered or unsigned container images** | Cosign OIDC keyless signing + SBOM attestation + Kyverno `ImageValidatingPolicy` | [policies/01-verify-image-signature.yaml](policies/01-verify-image-signature.yaml) | [evidence/day-3](evidence/day-3), [evidence/day-5](evidence/day-5) |
| **Mutable `:latest` tags** | Base images & deployments pinned by `@sha256` + Kyverno `ValidatingPolicy` | [policies/02-disallow-latest-tag.yaml](policies/02-disallow-latest-tag.yaml) | [evidence/day-5](evidence/day-5) |
| **Static DB passwords in Git/Pods** | Vault K8s Auth + dynamic 1h PostgreSQL roles injected via Agent Sidecar | [infra/kubernetes/postgres/secret.yaml.example](infra/kubernetes/postgres/secret.yaml.example) | [evidence/day-4](evidence/day-4) |
| **Lateral movement inside cluster** | Default-deny NetworkPolicies in `edge` and `payments-cde` + per-pod allow rules | [policies/03-0-default-deny-cde.yaml](policies/03-0-default-deny-cde.yaml) | [evidence/day-6](evidence/day-6) |
| **Over-privileged pods or users** | PSS `restricted` on `payments-cde` + scoped RBAC (`ci-deployer`, `developer-viewer`) | [policies/04-rbac-least-privilege.yaml](policies/04-rbac-least-privilege.yaml) | [evidence/day-5](evidence/day-5) |
| **Missing TLS / weak HTTP headers / CVEs** | `cert-manager` internal CA + Nginx security headers + Alpine patching (verified by OWASP ZAP) | [infra/kubernetes/cert-manager/01-internal-ca.yaml](infra/kubernetes/cert-manager/01-internal-ca.yaml), [infra/kubernetes/frontend/01-cm.yaml](infra/kubernetes/frontend/01-cm.yaml) | [evidence/day-1](evidence/day-1), [evidence/day-6](evidence/day-6) |
| **Seeded SQL injection (AppSec test)** | Caught by SonarQube SAST & confirmed by ZAP DAST; documented in triage register | `PaymentService.java` | [zap-dast-triage.md](docs/compliance/zap-dast-triage.md) |

---

## Docs & Evidence

- **Architecture Decision Records**: [docs/adr/](docs/adr/) (`001` tooling, `002` Vault secrets, `003` SonarQube hybrid OCI, `004` Cosign registry signing)
- **Threat Model**: [docs/threat-model/stride-baseline.md](docs/threat-model/stride-baseline.md)
- **Compliance & Triage**:
  - [docs/compliance/cis-benchmark-exceptions.md](docs/compliance/cis-benchmark-exceptions.md)
  - [docs/compliance/checkmarx-sast-comparison.md](docs/compliance/checkmarx-sast-comparison.md)
  - [docs/compliance/zap-dast-triage.md](docs/compliance/zap-dast-triage.md)
- **GitOps & Policies**: [infra/argocd/](infra/argocd/), [infra/kubernetes/](infra/kubernetes/), [policies/](policies/)
- **Daily Evidence Packs**: [evidence/day-1](evidence/day-1) through [evidence/day-6](evidence/day-6)

---

## Useful Commands

```bash
make vault-status                          # Check Vault seal & cluster state
make vault-unseal                          # Unseal Vault after node reboot (reads secrets/keys.env)
make bump-digest SVC=payments DIGEST=sha256:...  # Update pinned manifest digest (used by CI update-gitops)
```

---

## Known Lab Limitations

- **Ingress stays `Progressing` in Argo CD**: Bare-metal `kubeadm` has no cloud LoadBalancer or MetalLB, so `ingress-nginx` stays `EXTERNAL-IP <pending>` while the `frontend` pods themselves are `1/1 Running`.
- **Manual Vault Unseal**: Uses Shamir unseal keys (`make vault-unseal`) instead of cloud KMS auto-unseal.
- **`etcd` Encryption Key on Disk**: `EncryptionConfiguration` lives on the control-plane host rather than an external KMS/HSM.
- **Intentional SQLi in `payments-service`**: Left unpatched on purpose so SonarQube SAST and OWASP ZAP DAST have a real finding to catch and triage.
- **Synthetic Data Only**: Test cards and dummy credentials only—not a production CDE.
