# Enterprise SAST/SCA Pattern: SonarQube & Trivy vs. Checkmarx

> **Scope Note**: This project implements SAST and SCA hands-on using **SonarQube Community Build** and **Trivy** (see [ADR 001](../adr/001-tooling-decisions.md) and [ADR 003](../adr/003-sonarqube-hybrid-oci.md)). This note documents how the same pipeline pattern maps to **Checkmarx One / CxSAST** in an enterprise banking environment.

---

## 1. Pipeline Placement
In `.github/workflows/java-service-ci.yaml` and `frontend-ci.yaml`, scanning runs after unit tests and before container image build/push:

1. **Secret Scan (`Gitleaks`)**: Blocks hardcoded keys on every PR.
2. **SAST (`SonarQube` / Checkmarx CxSAST)**: Analyzes Java 21 + React/TypeScript source code for taint flows (e.g., SQL injection in `PaymentService.java`).
3. **SCA (`Trivy` / Checkmarx CxSCA)**: Scans Maven (`pom.xml`) and npm (`package-lock.json`) dependency trees for known CVEs.
4. **Gate**: A failed Quality Gate blocks downstream `build-and-push` and `cosign sign`.

In an enterprise Checkmarx setup, a single `checkmarx/ast-github-action` step replaces the separate SonarQube + dependency-SCA steps, submitting source + lockfiles to the Checkmarx tenant and polling for policy status.

---

## 2. Severity Gates
- **Critical / High**: Hard fail (`exit-code: 1` / Quality Gate `ERROR`). Blocks merge to `main` and prevents image signing.
- **Medium / Low**: Warning / backlog triage; tracked against SLA windows rather than blocking hotfixes.
- **New Code Focus**: Checkmarx incremental scans and SonarQube "Clean as You Code" prioritize regressions introduced in the PR diff rather than stalling teams on legacy tech debt.

---

## 3. Developer Triage & False-Positive Workflow
1. **Reproduce & Verify**: Confirm whether the flagged sink is reachable with untrusted input (e.g., SQL concatenation in `PaymentService.search` = True Positive; memory-safe JVM string overflow in DAST = False Positive).
2. **Fix First**: Remediate true positives in code (parameterized JPA queries, `apk upgrade`, dependency bumps) before touching exception configs.
3. **Time-Limited Exceptions**: If a finding is a false positive or accepted risk, suppress it explicitly with owner, reason, and expiry date:
   - **Here**: `.trivyignore.yaml` (`expired_at` + `statement`) and `.gitleaksignore` (commit-hash fingerprint).
   - **In Checkmarx**: Mark state as *Not Exploitable* / *Confirmed* in the Checkmarx UI with mandatory audit comment so compliance (PCI-DSS 6.3.1 / SOC 2 CC7.1) retains an immutable trail.
