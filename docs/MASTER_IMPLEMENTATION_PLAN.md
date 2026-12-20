# ALFA-PANEL Master Implementation Plan

**Status:** active engineering baseline; not a release or compliance certification  
**Planning baseline:** 2026-10-16  
**Target:** Debian 13, single VPS first, multi-tenant hosting panel, expandable to multiple managed servers  
**Delivery policy:** preserve existing work; implement in small reviewed milestones; never deploy to the live host as a side effect of a code change.

## 1. Product goal

Build a professional, secure, responsive and operationally reliable hosting control plane for administrators, resellers and customers. Initial managed workloads are Python and Java/Tomcat, with websites/domains, reverse-proxy ingress, DNS, TLS, databases, file operations, backups/restores, monitoring and host-security controls.

The product is not a root-shell wrapper. It records desired state, executes typed and authorized operations, verifies observed state, and exposes an honest result with recovery guidance.

## 2. Fixed decisions

- First deployment: one Debian 13 VPS; design stable interfaces for later additional agents.
- Control plane: modular Go monolith, separate job worker process where needed, and a separate narrowly privileged host agent.
- UI: preserve the current Next.js application unless baseline evidence justifies change.
- Primary control-plane database: PostgreSQL. Current bbolt data must be migrated deliberately; no blind deletion, implicit reset or unreviewed big-bang cutover.
- Job queue: PostgreSQL-backed durable jobs initially; do not add Redis or another queue until measured demand justifies it.
- Isolation: dedicated site identity and filesystem boundary as a baseline; containers with hardened profiles for untrusted application workloads.
- Ingress: retain the existing OpenResty/Nginx design unless a measured compatibility or operational issue justifies changing it.
- DNS/SSL: Cloudflare DNS and edge TLS for proxied domains; Cloudflare Origin CA for proxied origins; Let's Encrypt for DNS-only/direct access. Keep provider adapters replaceable.
- Git strategy: work on a feature branch/PR; never push to `main` or merge the PR automatically. Major milestones get a commit, CI run and PR progress update.
- Live safety: `deploy/install.sh`, firewall/SSH changes, service restarts and production migrations are not automatic steps in code implementation. They require a separate explicit deployment gate after prerequisites and rollback are verified.
- Secrets: never commit credentials, private keys, customer data, production dumps or unredacted diagnostic output.

## 3. Current-state caveats

The source and VPS state are a point-in-time assessment, not a claim of release readiness. The current working tree contains uncommitted source changes, timestamped backups, an untracked dependency checksum file and an unexpected file named `go-src/tatus --short`. These must be preserved and reviewed; do not use `git clean`, `git reset --hard`, blanket staging or blanket backup deletion. The current source uses bbolt for users, sessions and audit records, while the agreed target is PostgreSQL. A migration/export path and recovery plan are required. The repository's README and roadmap identify CI, host-level E2E, image supply-chain controls, performance testing and independent security review as release gates.

## 4. Target architecture

```text
Browser (admin / reseller / customer)
        | HTTPS, session security, CSRF/CORS controls
        v
Next.js UI  ---> versioned OpenAPI contract ---> Go API (unprivileged)
                                                   |
                          +------------------------+---------------------+
                          |                        |                     |
                     domain services          PostgreSQL            provider adapters
                          |                  users/tenants/          Cloudflare / ACME
                          |                  resources/jobs/audit      backup storage
                          v
                    durable job worker
                          |
                 typed local agent protocol
                          v
             restricted privileged host agent
                          |
       +------------------+-------------------------------+
       |                  |              |                |
    filesystem       Docker/limits   proxy/TLS        backup/restore
       |                  |              |                |
  tenant sites       Python/Tomcat    public ingress   protected storage
```

Control-plane processes and customer workloads must have separate identities and filesystem permissions. The browser must never receive the Docker socket, database credentials, provider tokens, private keys or agent access.

## 5. Full component inventory

See [Component Catalog](COMPONENT_CATALOG.md). Each component needs an owner module, API contract, authorization policy, audit event, test plan, health/metrics behavior, failure semantics and documented recovery path before it is called complete.

## 6. Dependency-ordered phases

### Phase 0 — Preserve and establish the baseline
- Record branch, HEAD, working-tree diff, untracked files, remotes, recent commits and current CI state.
- Preserve all local changes and backups; distinguish user work from generated noise without deleting either.
- Map current source, services, configuration, API, persistence, tests and deployment files.
- Run safe tests in a disposable build environment; do not install missing toolchains onto the production host merely for convenience.
- Produce verified/suspected/not-tested findings with evidence.
- **Exit:** current code and host inventory are reproducible; no pre-existing change was discarded.

### Phase 1 — Architecture, contracts and decision records
- Document module boundaries, threat model, API errors, job lifecycle, data ownership and tenant boundary.
- Publish OpenAPI and agent protocol contracts before adding endpoint implementations.
- Record decisions for PostgreSQL migration, container policy, ingress, DNS/SSL, secrets and release strategy.
- **Exit:** architecture docs match existing code and list all deviations.

### Phase 2 — Reproducible CI and supply-chain controls
- Fix workflow reliability and align package-manager commands with checked-in lockfiles.
- Keep Go tests/vet, frontend type/lint/build, disposable E2E, secret scan, vulnerability scan, systemd verification and SBOM.
- Add race tests where useful, migration tests, dependency review and artifact checksums.
- Pin third-party actions to verified immutable SHAs or an approved lockfile; grant minimum workflow token permissions.
- **Exit:** CI is actionable and repeatable, and failures identify the failing step. No release is called green based on unavailable logs.

### Phase 3 — Persistence and migrations
- Define repository interfaces and PostgreSQL schema for users, sessions, tenants, memberships, roles/permissions, audit events, sites, domains, provider credentials (references only), certificates, runtimes, backups and jobs.
- Use a supported PostgreSQL major, parameterized queries, transactions, foreign keys, unique constraints, tenant-scoped indexes and bounded connection pools.
- Add versioned migrations, startup schema checks and a backup-before-migration procedure.
- Create a one-time, dry-run-capable bbolt export/import tool with counts, checksums, collision detection and rollback instructions. Preserve the original bbolt file until post-migration verification and backup are complete.
- Never dual-write indefinitely; use a bounded migration/cutover plan.
- **Exit:** fresh install and upgrade paths pass; imported users/sessions/audit counts and protected fields reconcile; restore drill succeeds.

### Phase 4 — Identity, tenancy and audit
- Enforce server-side resource-level authorization for every API operation.
- Define admin, reseller and customer roles, tenant membership and resource ownership invariants.
- Harden login, password hashing, session lifecycle, CSRF, rate limits, MFA enrollment/recovery, session/device revocation and password reset.
- Ensure audit events capture actor, tenant, action, target, result, request/job ID and timestamp without secrets.
- **Exit:** negative cross-tenant/object/property/function authorization tests pass; session revocation is immediate; critical events are auditable.

### Phase 5 — Durable jobs and reconciliation
- Implement persisted job states, event history, idempotency keys, operation locks, retry classification, bounded exponential backoff, cancellation checkpoints and timeout handling.
- Track desired vs observed state and last verification.
- Recover safely after worker/host restart; never promise exactly-once side effects across external systems.
- **Exit:** crash-after-side-effect, timeout, retry, duplicate request and conflicting operation tests pass.

### Phase 6 — Privileged host agent
- Keep the API unprivileged and use a protected local Unix socket.
- Use typed versioned operations only; no arbitrary shell, Docker exec, executable path or environment passthrough.
- Validate caller identity, operation policy, tenant/resource ownership, filesystem roots, timeouts, output limits and protocol versions in the agent itself.
- Harden systemd units using supported sandboxing settings; test permissions against real operations before enabling restrictions.
- **Exit:** unauthorized caller/operation fails closed; agent restarts and interrupted jobs are safe; no public agent listener exists.

### Phase 7 — Website lifecycle vertical slice
- Deliver one complete flow: create site, assign owner/path, validate network and proxy config, start workload, health-check, inspect logs/status, stop/restart, update and delete.
- Keep all changes staged and validated; preserve last-known-good proxy config; report partial completion honestly.
- **Exit:** disposable E2E demonstrates lifecycle and recovery with tenant isolation.

### Phase 8 — DNS and hybrid SSL
- Implement provider-neutral DNS, certificate issuer and edge-TLS interfaces.
- Cloudflare: scoped tokens, zone discovery, safe DNS CRUD, proxy status, verification, rate-limit/retry handling and audit.
- SSL: edge certificate status, Origin CA lifecycle for proxied origins, Let's Encrypt ACME for direct/DNS-only, DNS-01 wildcard support, renewal, expiry monitoring and safe deployment.
- Never enable Full (strict) before hostname coverage and origin certificate verification; never disable TLS validation as a workaround.
- **Exit:** proxied, DNS-only, wildcard, renewal outage, mismatched certificate, propagation delay and token failure tests pass.

### Phase 9 — Runtime and database hosting
- Support explicitly selected Python and Tomcat versions with deterministic build/deploy, health checks, logs, restart policies and resource limits.
- Provision customer databases with per-tenant credentials and least-privilege grants; secrets never enter browser-visible payloads.
- Keep workload networking private by default, publish only ingress ports, block access to control-plane secrets/sockets and define egress policy.
- **Exit:** runtime isolation, quota enforcement, deployment rollback and cross-tenant attack tests pass.

### Phase 10 — Backup, restore and disaster recovery
- Back up site files, database data, configuration metadata and control-plane state consistently.
- Validate archive paths/types/links; stage restore; verify checksums; preflight space/ownership; preserve current target; recover partial failures.
- Encrypt off-host backups, separate keys from archives, configure retention and run scheduled restore drills.
- **Exit:** restore tests recover a working site and panel state; interrupted restore does not silently corrupt the original target.

### Phase 11 — Professional UI and product completeness
- Responsive accessible layouts; consistent loading/empty/error states; clear job progress and actionable errors.
- Admin: servers, users, tenants, security, system status, audit and global policy.
- Reseller/customer: tenant-scoped sites, domains, DNS, SSL, runtimes, databases, files, backups and usage.
- Replace mock/demo states with API-backed data or label unsupported capabilities explicitly.
- Generate/validate clients from OpenAPI where practical; add contract tests.
- **Exit:** keyboard/mobile UX review, API contract tests and role-based E2E pass.

### Phase 12 — Operations and production hardening
- Reproducible installer, config validation, systemd service identities, least privilege, upgrades, migrations, rollback and version reporting.
- Observability: structured redacted logs, health/readiness, queue/host metrics, disk/inode alarms, certificate expiry and backup alerts.
- Performance baselines for API latency, memory/CPU, job throughput, site startup and restore time on the actual VPS class.
- Independent security review and threat-model closure.
- **Exit:** production readiness checklist is evidenced; no unresolved critical security finding; backup and rollback drills demonstrated.

### Phase 13 — Multi-server expansion (after single-node release)
- Register remote agents, rotate/revoke agent identity, report capabilities/health, schedule work by server, and handle disconnection and version skew.
- Add cross-server placement and migration only after one-node behavior is stable.
- **Exit:** network partition, agent replacement, stale capabilities and server migration tests pass.

## 7. Definition of done for every change

1. Contract and authorization reviewed.
2. Tests cover success, denial and failure/recovery paths.
3. No secrets or customer data added to repository/logs.
4. `git diff --check`, lint, type checks, tests, vet/build and relevant security scans pass, or blockers are explicitly recorded.
5. Documentation, OpenAPI and migration notes updated.
6. Change is isolated in a focused commit on the feature branch.
7. GitHub Actions run is inspected; the PR receives a milestone summary and known limitations.
8. No production deployment, service restart, firewall/SSH change or migration without the deployment gate.

## 8. Resource/performance policy

- Avoid Redis, Kubernetes, a service mesh and separate microservices for the first single-node release.
- Bound Go concurrency, subprocesses, DB connections, upload sizes, logs, backup jobs and per-tenant resources.
- Use multi-stage, digest-pinned production images where images are built; minimize image layers and remove build tools from runtime images.
- Keep frontend bundle size and third-party dependencies measured; use the existing lockfile/package manager consistently.
- Benchmark rather than guessing; performance claims need repeatable measurements.
- Prefer boring supported components and explicit failure behavior over custom cryptography or custom protocol complexity.

## 9. Release blockers

- Unrestricted privileged command path or public agent socket.
- Cross-tenant access or unsafe path/restore behavior.
- Secrets/private keys exposed in logs, APIs, artifacts or source control.
- Invalid or destructive migration without backup and recovery path.
- TLS silently downgraded or origin certificate mismatch ignored.
- Unverified backup restoration or no documented panel recovery.
- CI status unknown or failures suppressed.
- No disposable end-to-end lifecycle evidence.
- Critical security finding unresolved.

## 10. Research references

- OWASP ASVS 5.0: https://owasp.org/projects/asvs
- OWASP API Security Top 10 (2023): https://owasp.org/www-project-api-security/
- NIST SSDF SP 800-218: https://csrc.nist.gov/pubs/sp/800/218/final
- PostgreSQL version support: https://www.postgresql.org/support/versioning/
- Docker Engine security: https://docs.docker.com/engine/security/
- systemd execution sandboxing: https://www.freedesktop.org/software/systemd/man/latest/systemd.exec.html
- Cloudflare API token permissions: https://developers.cloudflare.com/fundamentals/api/reference/permissions/
- Cloudflare SSL modes: https://developers.cloudflare.com/ssl/origin-configuration/ssl-modes/
- Let's Encrypt challenge types: https://letsencrypt.org/docs/challenge-types/
- GitHub Actions secure use: https://docs.github.com/en/actions/reference/security/secure-use


## 11. Repository audit update — 2026-10-18

**Reviewed branch/head:** `feat/production-hardening` at `fa03c3474820bd51c931c49830857928bdf97497` (PR #1; draft, not merged). The feature branch is 276 commits ahead of `main` and has no commits behind it at the time of review. This was a GitHub source/CI review; no VPS commands, deployment, service restart, or production mutation was performed.

### Verified CI evidence

Latest inspected PR workflow run: [run 39005797735](https://github.com/tonysebastine/alfa-panel/actions/runs/39005797735), using the PR merge commit. Results:

- **Pass:** Go tests and `go vet`.
- **Pass:** Next.js lint and build.
- **Pass:** Gitleaks secret scan.
- **Fail:** dependency/filesystem scan; `govulncheck` reports 2 vulnerabilities affecting 1 module. Trivy, systemd unit verification, SBOM generation and upload were skipped because the earlier scan step failed.
- **Fail:** disposable Docker E2E lifecycle script. Inspect and reproduce the first failing assertion/command before accepting lifecycle behavior.
- **Release decision:** CI is not green; passing jobs do not override failed security/E2E jobs.

### Prioritized next actions

1. **P0 — Resolve CI blockers:** capture the full vulnerability identifiers and dependency paths from `govulncheck`; update or safely mitigate affected dependencies, rerun the scan, then ensure Trivy, systemd verification and SBOM stages execute. Diagnose the E2E script's first failure and fix the underlying behavior, not merely the exit code.
2. **P0 — Validate site-domain input:** inspect and test the domain validation regex in `components/CreateSiteModal.tsx`. The PR diff shows doubled escaping in the regex literal; add positive/negative tests for ordinary FQDNs, malformed labels, slashes, backslashes and whitespace before approving.
3. **P1 — Persistence architecture:** current implementation uses bbolt for identity/session/audit data, while the fixed target architecture specifies PostgreSQL and durable jobs. Define schema, migration/export, rollback and recovery evidence before switching stores; do not reset or discard existing data.
4. **P1 — Deployment/rollback evidence:** test install, upgrade, rollback and interrupted operations on a disposable Debian 13 host; verify proxy reload/rollback, ACME renewal/expiry alerting, backup retention, encrypted off-host backup, and a real restore drill.
5. **P1 — Security/supply chain:** verify every production image is digest-pinned (not just that a policy exists), review agent socket peer authorization and least privilege, and complete an independent security review.
6. **P2 — Product completeness:** implement schema versioning/migrations, password reset/MFA recovery/session management, generated OpenAPI client contract tests, failure injection (proxy/Docker/disk-full/OOM/interrupted deploy), and measured load/performance thresholds.
7. **Release gate:** only mark v1.0 ready after all required CI jobs pass, E2E and restore/rollback evidence is attached to PR #1, blockers are closed, and a reviewer signs off. Keep the PR in draft until then.

### Audit limitations

This review used GitHub's current PR diff, commit metadata, workflow job summaries and available job logs. It did not execute code locally or on the VPS, did not validate the installed host state, and did not independently confirm behavior beyond the reported tests. The working-tree preservation and no-deploy constraints remain in force.


## 12. VPS reproduction addendum — 2026-10-18

The branch was cloned to the isolated test checkout `/opt/alfa-panel-ci-test-20261018`; the existing `/opt/alfa-panel-src` checkout was not modified. These tests ran in disposable Docker toolchain containers unless noted.

### Results from the test checkout

- **PASS:** Go tests and `go vet ./...` using the Go 1.26 toolchain.
- **PASS:** frontend ESLint and Next.js production build using Bun 1.4.3 (Next.js 15.5.27).
- **FAIL / reproduced:** disposable Docker E2E fails before creating a site. The script sets `PANEL_AGENT_SOCKET` to a random `/tmp/.../agent.sock`, but `resolveAgentSocketPath` in `go-src/cmd/panel-agentd/socket_security.go` explicitly rejects every non-default socket path; the agent exits with `PANEL_AGENT_SOCKET must be /run/alfa-panel/agent.sock; custom socket paths are not permitted`. The script then waits for a socket that can never appear. This is a test/agent configuration contract mismatch, not evidence that the site lifecycle itself failed.
- **FAIL:** `govulncheck ./...` reports two advisories in `github.com/docker/docker@v27.1.1+incompatible`: [GO-2026-4887](https://pkg.go.dev/vuln/GO-2026-4887) and [GO-2026-4883](https://pkg.go.dev/vuln/GO-2026-4883). The scanner output says no fixed version is available for the detected module version. Investigate current advisory metadata and supported Docker SDK upgrade paths; do not suppress the findings. If no fixed version is available, document reachability/impact and a reviewed mitigation, or keep the release blocked.
- **Cleanup caveat:** the E2E script builds `alfa-e2e-python:local` but its cleanup trap does not remove that image. Check for/remove only this test image after confirming no test still uses it.

### Required next changes

1. Fix the E2E harness safely: do not weaken the production socket-path restriction merely to make a test pass. Run the agent in a disposable isolated environment with its required runtime directory and socket permissions, or introduce a narrowly scoped, explicitly test-only socket-path override guarded against production use. Add a test proving production mode still rejects arbitrary socket paths.
2. Re-run the complete lifecycle assertions after the socket setup is corrected: create, start, health/status, backup, stop, delete, and cleanup of both container/network/image.
3. Resolve or formally disposition both Docker SDK advisories; rerun `govulncheck`, Trivy, systemd verification and SBOM generation. All required stages must execute and pass or have a documented, reviewed exception.
4. Frontend lint/build and Go tests/vet are green in the VPS test checkout, but this is not a production deployment or a full end-to-end pass.

**Safety boundary:** only the separate test checkout and disposable toolchain containers were used. No production services were restarted, no public ingress was changed, and no PR was merged.


## Architecture decision addendum — 2026-12-21

This addendum supersedes the earlier Go target-language statements in this document. It does not describe the current implementation as already migrated.

### Confirmed target

- Frontend: retain Next.js + TypeScript.
- Core API: Rust with Axum and Tokio.
- Privileged host agent: Rust, retaining a narrow typed-operation boundary.
- Background workers: Rust.
- Primary control-plane database: PostgreSQL, with explicit bbolt export/import and reconciliation.
- Workload isolation: Docker.
- Ingress: OpenResty/Nginx.
- API: preserve `/api/v1` compatibility where practical.

### Cryptography direction

Adopt hybrid-first PQC by default. The initial TLS 1.3 key-exchange target is X25519 + ML-KEM-768 (X25519MLKEM768), verified through negotiated-group tests. Evaluate ML-DSA-65 certificate/signature use only where the complete ecosystem supports it. Use AES-256-GCM for authenticated encryption, Argon2id for password hashing and envelope encryption for backups. Do not implement custom cryptography or silently downgrade required internal channels. Certificate signatures and TLS key exchange must be evaluated separately.

See [ADR-0002](decisions/ADR-0002-rust-backend-and-agent.md), [ADR-0003](decisions/ADR-0003-pqc-by-default.md) and [Rust + PQC Migration Plan](RUST_PQC_MIGRATION_PLAN.md).

### Migration and safety

- The current Go API, Go agent and bbolt store are the migration reference.
- Preserve existing source, data, deployment scripts and operational behavior.
- Stabilize CI and inventory API/agent contracts before porting.
- Implement Rust incrementally and compare behavior using shared tests.
- Do not remove Go until feature parity, migration reconciliation, security acceptance and rollback evidence pass.
- Do not deploy or migrate the live VPS as a side effect of documentation or code changes.

The prior phases and release gates remain applicable, but their backend implementation language is now Rust. All completion checkboxes must continue to reflect verified repository evidence, not planned work.
