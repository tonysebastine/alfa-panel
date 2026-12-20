# Rust + PQC Migration Plan

**Status:** Approved target direction; implementation work remains pending.
**Baseline date:** 2026-12-21
**Safety:** Documentation-only planning change. No runtime, server or production configuration is changed.

## 1. Target architecture

```text
Admin / Staff / Reseller / Customer browsers
                 |
          Next.js + TypeScript
                 |
       HTTPS / versioned OpenAPI
                 |
       Rust API (Axum + Tokio)
          |          |          |
       SQLx       Job engine   Provider adapters
          |          |          |
       PostgreSQL   Rust workers
                     |
             typed agent protocol
                     |
          Rust privileged host agent
                     |
          Docker / filesystem / proxy
           Tomcat / Python / backups
```

OpenResty/Nginx remains the ingress layer. Cloudflare remains an optional DNS/edge integration. PostgreSQL is the target primary store. Docker remains the workload isolation mechanism.

## 2. Work phases and exit gates

### Phase 0 — Repository and CI baseline
- Preserve all current branches, files, generated artifacts and user work.
- Record current HEAD, branch, workflows, API routes, Go modules, agent protocol, bbolt schemas and deployment assumptions.
- Diagnose existing CI failures with actionable logs.
- Triage dependency advisories; do not suppress findings without evidence.
- Make E2E cleanup retain failure diagnostics while redacting secrets.
- **Exit:** reproducible baseline, documented current behavior and no discarded work.

### Phase 1 — Contracts and threat model
- Freeze and document current `/api/v1` request/response/error behavior.
- Document typed agent operations and privilege boundaries.
- Define tenant, reseller, resource ownership and authorization invariants.
- Define job lifecycle, idempotency, retry and reconciliation semantics.
- Update threat model for Rust services, agent enrollment and PQC downgrade risks.
- **Exit:** reviewed API, agent and security contracts.

### Phase 2 — Rust toolchain and cryptographic proof
- Add a Rust workspace in a dedicated migration branch.
- Pin toolchain and dependencies; commit Cargo.lock.
- Build a minimal Axum service and a test client using the selected rustls provider.
- Verify X25519MLKEM768 negotiation in both directions on supported test environments.
- Add negative tests for classical-only negotiation on required internal paths.
- Record provider, crate versions, enabled features and negotiated group in CI artifacts.
- **Exit:** reproducible Rust build and cryptographic capability tests; no production traffic switched.

### Phase 3 — API foundation
- Implement health/readiness, configuration validation, request IDs and structured errors.
- Add authentication/session primitives using maintained libraries.
- Preserve API compatibility through contract tests.
- Add OpenAPI validation and authorization middleware.
- **Exit:** Rust API passes shared contract tests and security tests for its implemented scope.

### Phase 4 — PostgreSQL and data migration
- Design tenant-aware relational schema and versioned migrations.
- Implement SQLx repositories, transactions, constraints and bounded pools.
- Build dry-run bbolt export/import with counts, checksums, collision reporting and rollback.
- Preserve original bbolt files until reconciliation and restore verification are complete.
- **Exit:** fresh install, upgrade, import, reconciliation and restore tests pass.

### Phase 5 — Identity, tenancy and audit
- Implement users, memberships, tenant hierarchy and resource ownership.
- Enforce authorization at every API and agent operation.
- Add cross-tenant IDOR, privilege escalation and reseller hierarchy tests.
- Add protected, redacted audit records.
- **Exit:** all tenant-isolation and authorization gates pass.

### Phase 6 — Rust worker and agent
- Implement durable PostgreSQL-backed jobs with bounded retries and idempotency.
- Port typed agent protocol and operation allowlists.
- Secure local Unix socket and remote hybrid-PQC mTLS.
- Add agent enrollment, revocation, rotation, version negotiation and safe updates.
- **Exit:** unauthorized operations fail closed; interruption/retry/recovery tests pass.

### Phase 7 — Hosting runtime parity
- Port Docker lifecycle and dedicated network/volume policy.
- Port Tomcat and Python provisioning, runtime selection, logs, health checks and limits.
- Port file operations, proxy config validation/atomic activation, firewall and backups.
- Keep last-known-good state on failed updates.
- **Exit:** Go/Rust behavior comparison and disposable-host E2E pass for each vertical slice.

### Phase 8 — Deployment engine and product features
- Add Git-based builds, isolated build environments, staged releases and rollback.
- Complete DNS, certificate lifecycle, databases, backup retention, usage and notifications.
- Add reseller/customer/admin/staff workflows backed by real API data.
- **Exit:** end-to-end user journeys, authorization and recovery tests pass.

### Phase 9 — Multi-server and production hardening
- Add server enrollment, capability inventory, scheduling and workload placement.
- Test disconnected agents, partial failures and capacity exhaustion.
- Complete performance, failure-injection, backup/restore, security and independent review.
- **Exit:** production release checklist and rollback evidence accepted.

### Phase 10 — Go retirement
- Confirm complete API, agent, worker, installer, operational and security parity.
- Run full regression and migration restore drills.
- Obtain explicit review of removal scope.
- Remove Go only in a separate reviewed change after acceptance.
- **Exit:** no required Go runtime dependency remains and rollback strategy is documented.

## 3. Security rules

- No custom cryptography.
- No arbitrary shell or generic Docker exec exposed to users.
- No silent classical-only downgrade for mandatory internal channels.
- No claim of PQC protection without negotiated-algorithm evidence.
- Treat certificate signature algorithms separately from TLS key exchange.
- Protect keys independently from encrypted data and backups.
- Do not log secrets, private keys, tokens or decrypted credential material.
- Use least privilege for API, worker, agent and workloads.
- Fail closed on invalid agent identity, operation, tenant ownership or protocol version.

## 4. CI gates

- Rust fmt, clippy and tests.
- Frontend lint, type checks and build.
- API OpenAPI and compatibility tests.
- PostgreSQL migration and data-import tests.
- Agent protocol and privilege-boundary tests.
- Tenant isolation and authorization tests.
- Docker/Tomcat/Python disposable E2E.
- PQC negotiation and downgrade tests.
- Dependency audit, secret scan and SBOM.
- Failure injection, backup/restore and rollback tests.

CI must retain useful diagnostics on failure and must not convert missing evidence into a pass.

## 5. Current implementation vs target

The current main branch is Go-based. Existing Go API, agent, bbolt persistence, Docker integration and operational scripts are the migration reference. PostgreSQL is a documented target, not proof that the migration is implemented. This plan does not mark Rust, PQC, PostgreSQL migration or production readiness as completed.

## 6. Immediate backlog

- [ ] Re-run and diagnose current CI failures.
- [ ] Triage Docker dependency advisories and select supported remediation.
- [ ] Improve E2E diagnostic retention and redaction.
- [ ] Inventory Go API routes and agent operations.
- [ ] Capture bbolt schema and migration requirements.
- [ ] Define Rust workspace and pinned toolchain.
- [ ] Build hybrid-PQC TLS proof of capability.
- [ ] Define PostgreSQL tenant schema and migration test plan.
- [ ] Implement Rust API vertical slice.
- [ ] Implement Rust agent vertical slice.
- [ ] Port workloads incrementally and compare behavior.
- [ ] Complete security and production acceptance evidence.

## 7. Definition of done

A phase is complete only when implementation, contract, authorization, tests, documentation, observability, failure behavior and recovery evidence are aligned. A design decision or passing unit test alone is not production readiness.
