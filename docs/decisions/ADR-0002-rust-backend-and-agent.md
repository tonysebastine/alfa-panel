# ADR-0002: Rust for the API, host agent and workers

- **Status:** Accepted architecture direction; implementation not started by this ADR.
- **Date:** 2026-12-21
- **Scope:** Core API, privileged host agent and background workers.

## Context

The current repository contains a Go API and a separate privileged Go agent. The product direction requires a maintainable multi-tenant hosting control plane for Tomcat and Python workloads, with a narrow privilege boundary and future multi-server operation.

## Decision

Rust is the target implementation language for:
- the browser-facing core API;
- the privileged host agent;
- background workers and reconciliation processes;
- shared backend/domain libraries.

Keep the existing Next.js + TypeScript frontend. Keep PostgreSQL as the target primary control-plane database, Docker as the workload isolation layer, and OpenResty/Nginx as ingress. Preserve the versioned `/api/v1` contract where practical.

The initial Rust stack is:
- Axum for HTTP routing;
- Tokio for asynchronous execution;
- SQLx for PostgreSQL access and compile-time/query validation where practical;
- Serde for typed serialization;
- rustls for TLS;
- tracing and OpenTelemetry for observability;
- Bollard or a reviewed Docker Engine API client for Docker operations;
- OpenAPI as the API contract.

Exact crate versions and feature flags must be selected from current maintained releases during implementation and committed in Cargo.lock. Avoid speculative dependencies.

## Migration constraints

1. Treat Go as the current implementation and behavioral reference, not as disposable code.
2. Do not delete, rename or disable Go components during the initial Rust work.
3. Stabilize CI and capture baseline API/integration behavior first.
4. Implement Rust in incremental vertical slices behind compatible contracts.
5. Compare Go and Rust behavior using shared contract and integration tests.
6. Preserve bbolt data and implement a verified migration to PostgreSQL before any cutover.
7. Retire Go only after feature parity, security review, operational runbooks and rollback evidence are accepted.
8. Do not deploy to the live VPS as a side effect of this migration.

## Privileged agent requirements

The Rust agent remains a narrow privileged boundary:
- typed, versioned operations only;
- no arbitrary shell, executable path, Docker exec or environment passthrough;
- independent authorization and input validation inside the agent;
- strict filesystem roots and symlink/race protections;
- bounded timeouts, output sizes and resource use;
- authenticated local IPC and authenticated hybrid-PQC mTLS for remote agents where supported;
- auditable operation IDs, outcomes and recovery states.

## Consequences

Rust increases the need for disciplined async, ownership and dependency practices, but provides memory-safety benefits for critical control-plane and privileged-agent code. It does not remove the need for authorization, sandboxing, threat modeling, fuzzing or operational testing.

This ADR changes the target architecture only. It does not assert that Rust components exist or that the current Go implementation is insecure.
