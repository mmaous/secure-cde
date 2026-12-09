# ADR 003: Hybrid Split-Plane SAST Architecture (Oracle Cloud Infrastructure)

## Status
Accepted

## Context
SonarQube Community Build requires 2–4 GB RAM and dedicated Elasticsearch indexing. Running SonarQube inside the 3-node local Kubernetes cluster (each node limited to 4 GB RAM) starves payment workloads of memory. Furthermore, GitHub-hosted Actions runners (`ubuntu-latest`) cannot directly access localhost services running on a private development workstation without reverse tunnels or complex self-hosted runners.

## Decision
We adopt a **Hybrid Split-Plane Architecture**:
1. **Dedicated OCI ARM Compute Instance**: SonarQube is deployed in Docker on an Oracle Cloud Infrastructure (OCI) Always-Free Ampere ARM instance (`VM.Standard.A1.Flex`, 1 OCPU / 6 GB RAM allocation, provisioned via Terraform with `cloud-init`).
2. **Secure Ingress & Firewall**: VCN security lists and `iptables` allow only SSH (`var.admin_cidr`) and Caddy TLS on ports 80/443 (`sonarqube.mmlabs.me`). SonarQube binds to `127.0.0.1:9000` only and is reverse-proxied over HTTPS by Caddy.
3. **Public CI Integration**: GitHub-hosted runners scan the code in CI and submit analysis directly to the OCI SonarQube endpoint over HTTPS/TLS, enforcing PR blocking quality gates before code reaches the deployment pipeline.

## Architecture

```mermaid
flowchart LR
    subgraph GHA["GitHub Actions Cloud (Hosted Runners)"]
        Runner["ubuntu-latest Runner"]
        Maven["Maven Test & Sonar Scan"]
    end

    subgraph OCI["Oracle Cloud Infrastructure (Split-Plane)"]
        Sonar["SonarQube Community (Docker / 4GB RAM)"]
        Gate["Quality Gate Evaluator"]
    end

    subgraph LOCAL["Local K8s Cluster (M1 VMware)"]
        Cluster["Workload Cluster (Payments, Ledger, DB)"]
    end

    Runner -->|"Execute SAST Scan"| Maven
    Maven -->|"POST Analysis / Results"| Sonar
    Sonar -->|"Pass/Fail Webhook / Status"| Gate
    Gate -->|"Block / Allow Merge"| Runner
    Runner -.->|"Only Clean Commits Deployed"| Cluster
```

## Consequences
- **Positive**: Offloads 3+ GB RAM from local Apple Silicon host and VMware nodes; allows standard GitHub-hosted CI runners to run scans seamlessly without local tunnel hacks.
- **Negative**: Requires maintaining an external cloud compute instance and firewall ingress configuration.
