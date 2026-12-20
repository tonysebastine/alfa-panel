# ALFA-PANEL

Production-oriented multi-tenant hosting control plane for Tomcat and Python workloads.

## Engineering plan

- [Master implementation plan](docs/MASTER_IMPLEMENTATION_PLAN.md)
- [Rust + PQC migration plan](docs/RUST_PQC_MIGRATION_PLAN.md)
- [Component catalog](docs/COMPONENT_CATALOG.md)
- [Security acceptance matrix](docs/SECURITY_ACCEPTANCE_MATRIX.md)
- [Security baseline findings](docs/SECURITY_BASELINE_FINDINGS.md)
- [PostgreSQL architecture decision](docs/decisions/ADR-0001-postgresql-control-plane.md)
- [Rust backend and agent decision](docs/decisions/ADR-0002-rust-backend-and-agent.md)
- [Hybrid post-quantum cryptography decision](docs/decisions/ADR-0003-pqc-by-default.md)

These documents distinguish current implementation from target architecture. They describe required evidence and do not claim that every listed feature is implemented or certified.

## Current implementation (main branch baseline)

- Next.js frontend.
- Go API and separate privileged Go agent.
- Typed local agent protocol and Docker workload integration.
- OpenResty/Nginx ingress.
- Embedded bbolt identity/session/audit store.
- Hardened container configuration.

## Target architecture

- Next.js + TypeScript frontend retained.
- Rust API (Axum/Tokio), Rust privileged agent and Rust background workers.
- PostgreSQL as primary control-plane database.
- Docker for isolated Tomcat and Python workloads.
- OpenResty/Nginx ingress and Cloudflare integrations.
- Hybrid-first PQC security baseline, with verified TLS 1.3 X25519 + ML-KEM-768 key exchange on required supported links.

The Go implementation remains the migration reference until Rust feature parity, security tests, data migration and operational rollback are verified. The PQC policy does not imply that every existing endpoint or certificate is already PQC-capable.

## Production setup (current Go implementation)

1. Install Docker, Go 1.26+, OpenResty proxy infrastructure and required ACME tooling.
2. Configure /etc/alfa-panel/api.env from .env.example.
3. Use deploy/install.sh as root.
4. Verify systemctl status alfa-panel-agent alfa-panel-api, the ACME and backup timers, and curl http://127.0.0.1:8088/healthz.
5. Put the frontend behind HTTPS and configure PANEL_CORS_ORIGINS with the exact frontend origin.
6. If using Cloudflare Tunnel, expose only the localhost API listener through the tunnel; never expose the agent socket.

This setup describes the existing Go-based deployment only. It is not the future Rust installation procedure.

## Security

Read SECURITY.md before production deployment. PQC requirements and acceptance evidence are documented in ADR-0003 and the Rust + PQC migration plan.

## API

OpenAPI contract: docs/openapi.yaml.

## Operations

Read docs/OPERATIONS.md and docs/ROADMAP.md.

## Deployment rollback

Installations are versioned under /opt/alfa-panel/releases. To roll back, run deploy/rollback.sh as root or specify an exact release directory.

## Release status

The repository is a production-hardening candidate. Host-level E2E, CI health, migration verification, failure-injection and rollback drills, and independent security review remain release gates. No certification or PQC deployment claim is made by this repository.
