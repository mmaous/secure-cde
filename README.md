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
flowchart LR
    subgraph CI["1. CI Supply Chain"]
        D["Signed Commit"] --> G["Gitleaks + Trivy + SonarQube"]
        G --> B["Build @sha256 Images"]
        B --> S["Cosign Sign + SBOM"]
        S --> R[("GHCR")]
        S --> U["update-gitops"]
    end

    subgraph GIT["2. GitOps & Policy"]
        U -->|"Bump @sha256"| REPO[("Git: infra/kubernetes")]
        REPO -->|"Pull sync"| ARGO["Argo CD"]
        ARGO --> KYV["Kyverno + PSS + RBAC"]
    end

    subgraph K8S["3. Cluster Runtime (Default-Deny + etcd Encryption)"]
        ING["Ingress TLS"] --> FE["frontend (edge)"]
        FE --> PAY["payments-service"]
        PAY --> PG[("PostgreSQL")]
        LED["ledger-service"] --> PG
        V["HashiCorp Vault"] -.->|"Dynamic 1h Creds"| PAY
        V -.->|"Dynamic 1h Creds"| LED
    end

    KYV -->|"Admits signed pods"| K8S
```

---

## How Things Are Protected

- **CI & Supply Chain**: Every push runs Gitleaks, Trivy (IaC + dependencies), and SonarQube. Images build multi-arch on pinned `@sha256` bases, get signed keylessly with Cosign (OIDC) + a CycloneDX SBOM, and CI bumps the new digest into `infra/kubernetes/` (`[skip ci]`).
- **Admission & Policy**: Argo CD pulls manifests from Git, and Kyverno blocks anything unsigned or tagged `:latest`. `payments-cde` enforces Pod Security `restricted` and scoped RBAC (`ci-deployer`, `developer-viewer`).
- **Secrets & Network**: PostgreSQL has no static passwords—Vault issues 1-hour credentials via K8s Auth and an Agent sidecar. Default-deny NetworkPolicies isolate `edge` and `payments-cde` so only `frontend -> payments-service -> postgres` and `ledger-service -> postgres` can talk.
- **TLS & AppSec**: `cert-manager` issues internal CA certs for `ingress-nginx`, Nginx sets strict security headers, and OWASP ZAP DAST verified the Alpine/header fixes (while leaving one deliberate SQLi in `PaymentService.java` for SAST/DAST proof).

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
- **Local Cluster Outside Terraform**: The 3-node Kubernetes cluster runs on local VMware and is not managed by Terraform; only the OCI SonarQube host and its network are IaC.
