# ALFA-PANEL Production Roadmap

This file is the dependency-aware implementation checklist. A phase is only considered complete when code, API, UI, security controls, tests, documentation, and CI are aligned.

## Completed in production-hardening

- [x] Per-site Docker network model and proxy attachment
- [x] Read-only rootfs, tmpfs, no-new-privileges and capability hardening
- [x] Arbitrary container exec removed from API/control UI
- [x] Persistent embedded identity/session/audit store
- [x] RBAC enforcement on site, user, backup and audit APIs
- [x] Encrypted TOTP secrets at rest
- [x] Refresh-token persistence and rotation
- [x] Typed privileged Unix-socket agent
- [x] Site creation/lifecycle routed through the agent
- [x] Secure file management routed through the agent
- [x] Typed WAR staging/activation
- [x] Backup/restore with pre-restore backup
- [x] Exact-domain destructive deletion confirmation
- [x] Strict CORS origin allowlist
- [x] Trusted proxy CIDR validation
- [x] Production API entrypoint and hardened systemd units
- [x] Installer and operations documentation
- [x] Production authentication UI
- [x] User/RBAC/audit settings UI
- [x] Simulated Docker console removed from production UI
- [x] Runtime ownership alignment for non-root workloads
- [x] Dependency/security scan and SBOM CI stages

## Remaining release gates

- [x] ACME HTTP-01/DNS-01 certificate lifecycle integrated with the production proxy deployment
- [x] Certificate renewal scheduler; expiry monitoring/notifications remain a release validation task
- [ ] Full reverse-proxy deployment/upgrade lifecycle
- [ ] Database migration/versioning framework for future store schema changes
- [ ] Full user lifecycle: password reset, MFA enrollment/recovery, session/device management UI
- [x] Backup retention scheduler and optional encrypted off-host backup target
- [x] Host firewall/nftables typed management
- [x] Host metrics and container runtime telemetry endpoints
- [x] Real-time log streaming UI using authenticated access tokens
- [x] API OpenAPI specification; generated client contract tests remain
- [x] Disposable Docker E2E environment in CI
- [ ] Failure-injection tests: proxy failure, Docker failure, disk full, OOM, interrupted deployment
- [ ] Upgrade/rollback automation with migration rollback
- [x] Container image digest policy and image vulnerability scanning
- [ ] Performance/load benchmarks and regression thresholds
- [ ] Independent security review/penetration test
- [ ] Final compliance evidence package

## Definition of Done

A phase is not closed by code alone. It requires:

1. Backend implementation.
2. Privilege boundary review.
3. Tenant-isolation review.
4. API authorization tests.
5. Frontend UX and responsive-state review.
6. Performance impact review.
7. Failure/rollback behavior.
8. CI green.
9. Documentation updated.
10. E2E evidence on a disposable host where infrastructure behavior is involved.

## Release status

The branch is a production-hardening candidate, not yet a v1.0 release. Infrastructure E2E and the remaining release gates must pass before production certification.

The latest GitHub Actions runs currently report all jobs as failed with no downloadable job logs/step data exposed by the GitHub integration. This is treated as an infrastructure/runner verification blocker rather than evidence that the implementation is green. The release remains blocked until CI produces actionable results.


## Rust + PQC architecture migration (approved target; not yet implemented)

The target backend language is Rust for the API, privileged host agent and background workers. Keep the Next.js + TypeScript frontend. PostgreSQL remains the target primary store. Preserve the current Go implementation until incremental Rust replacements pass feature-parity, security and recovery gates.

See [Rust + PQC Migration Plan](RUST_PQC_MIGRATION_PLAN.md), [ADR-0002](decisions/ADR-0002-rust-backend-and-agent.md) and [ADR-0003](decisions/ADR-0003-pqc-by-default.md).

### Immediate backlog

- [ ] Re-run and diagnose current CI failures with actionable logs.
- [ ] Triage Docker dependency advisories; document upgrade or mitigation evidence.
- [ ] Improve E2E failure diagnostics and secret redaction.
- [ ] Inventory existing Go API routes, agent operations and bbolt schemas.
- [ ] Define Rust workspace, pinned toolchain and dependency policy.
- [ ] Prove hybrid X25519 + ML-KEM-768 TLS 1.3 negotiation using the selected Rust provider.
- [ ] Add negative tests that reject classical-only downgrade on mandatory internal channels.
- [ ] Define PostgreSQL tenant schema and bbolt migration/reconciliation tests.
- [ ] Implement Rust API and agent vertical slices behind compatible contracts.
- [ ] Port Tomcat, Python, Docker, proxy, DNS, SSL and backup behavior incrementally.
- [ ] Complete cross-tenant, failure-injection, restore and rollback acceptance tests.

### PQC acceptance gates

- [ ] Verify negotiated key-exchange group for every required internal TLS path.
- [ ] Test Cloudflare client-to-edge and edge-to-origin connections separately where applicable.
- [ ] Inspect certificate signature algorithms separately from TLS key exchange.
- [ ] Verify remote agent mTLS, enrollment, rotation and revocation.
- [ ] Verify AES-256-GCM envelope-encrypted backups, key separation, rotation and restore.
- [ ] Pin/audit crypto dependencies and include them in the SBOM.
- [ ] Document any external compatibility exception; no silent fallback.

**Status note:** Rust implementation, PostgreSQL migration and PQC deployment are not marked complete by this planning update. Existing Go-based production instructions remain applicable only to the current implementation.
