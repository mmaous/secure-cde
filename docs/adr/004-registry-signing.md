# ADR 004: Software Supply Chain Security with Cosign Keyless Signing & GHCR

## Status

Accepted

## Context

DORA (EU 2022/2554) and PCI-DSS v4.0.1 Req 6.5 mandate verifiable software supply chain integrity. Traditional container signing relies on long-lived private GPG or RSA keys stored as CI secrets. If CI secrets are compromised, malicious actors can forge valid container signatures indefinitely.

## Decision

We implement **Sigstore Cosign Keyless Signing** with **GitHub Container Registry (GHCR)**:

1. **GitHub OIDC Identity**: The GitHub Actions runner requests a short-lived OIDC token from GitHub's token authority (`token.actions.githubusercontent.com`).
2. **Fulcio Ephemeral Certificates**: Cosign exchanges the OIDC token with Fulcio for a short-lived X.509 certificate binding the container digest to the repository and workflow identity (`https://github.com/mmaous/secure-cde/.github/workflows/ci.yml@refs/heads/main`).
3. **Rekor Transparency Log**: The cryptographic proof is recorded immutably in Rekor's public transparency log.
4. **SBOM Attestation**: Container images are packaged with CycloneDX SBOMs via Syft/Trivy and cryptographically attested to the image digest using Cosign.

## Architecture

```mermaid
sequenceDiagram
    autonumber
    participant GHA as GitHub Actions Runner
    participant OIDC as GitHub OIDC Provider
    participant Fulcio as Sigstore Fulcio (CA)
    participant Rekor as Sigstore Rekor (Log)
    participant GHCR as GitHub Container Registry
    participant K8s as Cluster (Kyverno)

    GHA->>OIDC: Request OIDC Identity Token
    OIDC-->>GHA: Return Signed JWT (claims: repo, workflow, sha)
    GHA->>Fulcio: Exchange JWT for Ephemeral Signing Cert
    Fulcio-->>GHA: Issue X.509 Cert (valid ~10 min)
    GHA->>Rekor: Submit Signature & Hash Entry
    Rekor-->>GHA: Return Inclusion Proof
    GHA->>GHCR: Push Container Image + Signature + SBOM Attestation
    K8s->>GHCR: Pull Image & Verify Signature via Kyverno (OIDC Issuer Check)
```

## Consequences

- **Positive**: Zero static signing keys to store, rotate, or leak. Cryptographic guarantee that only images built by this repository's approved workflow can be scheduled.
- **Negative**: Relies on Sigstore public infrastructure availability during CI builds (fallback to key-based signing documented for air-gapped environments).
