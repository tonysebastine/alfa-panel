# ADR-0003: Hybrid post-quantum cryptography by default

- **Status:** Accepted security direction; deployment capability must be verified per connection.
- **Date:** 2026-12-21

## Context

ALFA-PANEL manages privileged infrastructure operations, customer workloads, credentials, certificates and backups. Long-lived confidentiality and future quantum-capable adversaries make harvest-now/decrypt-later risk relevant. PQC must be designed into the platform rather than bolted on later.

## Decision

Adopt a **hybrid-first PQC policy** using standardized, maintained implementations. "PQC by default" does not mean claiming every component is already quantum-safe or forcing unsupported PQC-only configurations.

### Standards and baseline

| Purpose | Baseline |
|---|---|
| Hybrid TLS 1.3 key exchange | X25519 + ML-KEM-768 (commonly named X25519MLKEM768) |
| PQ key encapsulation | ML-KEM-768, NIST FIPS 203 |
| PQ signatures | ML-DSA-65, NIST FIPS 204, only where certificate and ecosystem support is verified |
| Hash-based signatures | SLH-DSA, NIST FIPS 205, for specifically reviewed use cases |
| Symmetric encryption | AES-256-GCM |
| Password hashing | Argon2id |
| Key derivation | HKDF-SHA-384 |
| Hash functions | SHA-384 / SHA-512 |

Use standardized protocol constructions and maintained libraries. Never invent a hybrid combiner, certificate profile or cryptographic protocol.

## TLS implementation policy

- Use TLS 1.3.
- For Rust services, evaluate rustls with the aws-lc-rs provider and its post-quantum preference support.
- Pin and audit provider/crate versions and Cargo features.
- Verify the actual negotiated key-exchange group in automated tests; configuration intent alone is insufficient.
- Test inbound, outbound, agent, Cloudflare-edge and origin TLS legs independently.
- Distinguish hybrid key exchange from certificate signature algorithms. A hybrid KEX does not prove the certificate chain is PQ-signed.
- Internal control-plane links must not silently downgrade. If a required hybrid connection cannot be negotiated, fail closed or use a separately approved, documented exception.
- External compatibility exceptions must be explicit, scoped, observable and reviewable.

## Agent communication

- Local-only agent IPC may use a protected Unix domain socket with strict peer credentials, ownership and permissions. Do not mislabel a local socket as a PQC TLS connection.
- Remote agent communication must use authenticated TLS 1.3 and hybrid key exchange when supported by both endpoints.
- Agent enrollment, identity binding, certificate/key rotation, revocation and replay protection are mandatory design topics.

## Data at rest and backups

- Use authenticated encryption (AES-256-GCM) for sensitive stored data and backup payloads.
- Use envelope encryption with data-encryption keys separated from key-encryption keys.
- Keep keys separate from backup archives and ordinary database backups.
- Define key rotation, access control, revocation, escrow/recovery and restore drills.
- Use ML-KEM only through a vetted standardized key-establishment/wrapping construction; do not create a custom hybrid storage format.

## Provider and compatibility caveats

Cloudflare client-to-edge and edge-to-origin are separate TLS connections. OpenResty/Nginx capability depends on the linked TLS library and build. Browser support, origin certificate signature support and key exchange support are separate questions. Each leg must be measured and recorded; do not infer support from a vendor feature announcement.

## Required acceptance evidence

- Tests prove negotiated hybrid key exchange for every required internal TLS path.
- Negative tests prove mandatory internal channels reject classical-only downgrade.
- External compatibility exceptions are listed and tested.
- Certificate signature algorithms are inspected separately from key exchange.
- Backup encryption, key separation, rotation and restore are tested.
- Crypto dependencies are pinned, audited and included in the SBOM.
- No custom cryptographic algorithm or protocol implementation is present.

## Consequences

Hybrid operation preserves classical interoperability while adding standardized post-quantum key establishment. It is a migration baseline, not a blanket certification that all data, certificates, endpoints or third-party services are quantum-safe.
