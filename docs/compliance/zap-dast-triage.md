# OWASP ZAP DAST Triage Register

- **Owner**: mhand
- **Runs**:
  - **Run 1 (`zap/`, 2026-12-03)**: Initial scan before Nginx header hardening and `/api/v3/api-docs` exposure.
  - **Run 2 (`zap-after/`, 2026-12-03)**: Post-patch scan after CVE fixes (`apk upgrade`), `01-cm.yaml` security headers, and live Springdoc OpenAPI import.

---

## 1. Frontend Baseline (`edge`)

**Run 1 ➔ Run 2 Delta**: Eliminated 8 passive header findings (`CSP Header Not Set`, `X-Frame-Options`, `X-Content-Type-Options`, `Permissions-Policy`, `COEP`, `COOP`, `CORP`, and `Server` version leak).

| Finding | Risk | Status / Decision | Notes / Reason | Owner | Date |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Content Security Policy (CSP) Header Not Set | Medium | **Fixed** (`zap-after`) | Added CSP header in `infra/kubernetes/frontend/01-cm.yaml`. | mhand | 2026-12-03 |
| Missing Anti-clickjacking Header (`X-Frame-Options`) | Medium | **Fixed** (`zap-after`) | Added `X-Frame-Options "SAMEORIGIN"` + CSP `frame-ancestors 'self'`. | mhand | 2026-12-03 |
| `X-Content-Type-Options` / `Permissions-Policy` / `COEP` / `COOP` / `CORP` | Low | **Fixed** (`zap-after`) | Added all hardening headers to `01-cm.yaml`. | mhand | 2026-12-03 |
| Server Leaks Version Info (`Server: nginx/...`) | Low | **Fixed** (`zap-after`) | Added `server_tokens off;` in `01-cm.yaml`. | mhand | 2026-12-03 |
| CSP: Failure to Define Directive with No Fallback | Medium | Accept (backlog) | Missing explicit `base-uri 'self'` / `form-action 'self'` / `object-src 'none'` directives in CSP. Easy follow-up hardening. | mhand | 2026-12-03 |
| CSP: `style-src unsafe-inline` | Medium | Accept (lab) | Required for inline styles in UI bundle; would replace with nonces/hashes in prod. | mhand | 2026-12-03 |
| Sub Resource Integrity (SRI) Attribute Missing | Medium | False Positive | Vite serves local hashed assets from same origin; no third-party CDN scripts loaded. | mhand | 2026-12-03 |

---

## 2. Payments API (`payments-cde`)

**Run 1 ➔ Run 2 Note**: In Run 2, `/api/v3/api-docs` was properly exposed via Springdoc 3.2.1, allowing ZAP to import and actively fuzz all endpoints.

| Finding | Risk | Status / Decision | Notes / Reason | Owner | Date |
| :--- | :--- | :--- | :--- | :--- | :--- |
| SQL Injection (`GET /api/payments/search?cardNumber='`) | High | **Confirmed Seeded Flaw** (Day 7 target) | ZAP caught the deliberate string-concatenation SQLi in `PaymentService.java:57`. Kept intentionally for Day 7 (`SEC-701`) end-to-end flaw-to-control proof (caught by both SonarQube SAST and ZAP DAST); remediate by switching to parameterized JPA query. | mhand | 2026-12-03 |
| Buffer Overflow (`POST /api/payments`, `amount` field) | Medium | False Positive (Fixed `400` mapping) | ZAP sent a 2000-char string to a numeric `amount` field; Java/JVM is memory-safe. `GlobalExceptionHandler` now maps `HttpMessageNotReadableException` to `400`. | mhand | 2026-12-03 |
| Spring Actuator Information Leak (`/actuator/health`) | Medium | False Positive / Accept | Only `/actuator/health` liveness/readiness probe paths are enabled inside `payments-cde` for Kubernetes health checks. | mhand | 2026-12-03 |
| Server Error `500` on Fuzzed Requests (4 instances) | Low | **Fixed** | Triggered by active fuzzer malformed JSON/types in Run 2. `GlobalExceptionHandler` now maps `HttpMessageNotReadableException` to `400` and strips stack traces. | mhand | 2026-12-03 |
| Missing `X-Content-Type-Options` / `CORP` on Direct API | Low | Accept | Headers are enforced at the `edge` Nginx proxy (`01-cm.yaml`) for external clients; `payments-cde` is isolated from external ingress by NetworkPolicies. | mhand | 2026-12-03 |

---

## Evidence Links
- **Run 1 (Before)**: [evidence/day-6/zap/](../../evidence/day-6/zap/)
- **Run 2 (After)**: [evidence/day-6/zap-after/](../../evidence/day-6/zap-after/)
