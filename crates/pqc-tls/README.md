# ALFA-PANEL PQC TLS proof

This crate is an isolated capability test, not yet a production dependency of the
current Go control plane.

## What it proves

- Uses rustls 0.23.49 with the aws-lc-rs provider.
- Restricts the test connection to TLS 1.3.
- Performs a real local client/server TLS handshake.
- Asserts the negotiated key-exchange group is exactly
  `X25519MLKEM768` (X25519 + ML-KEM-768).
- Fails the test if a classical group is reported as the required hybrid group.

## What it does not prove

- The temporary self-signed certificate uses a classical signature. This is a
  key-exchange test, not a PQ certificate-signature test.
- It does not establish Cloudflare edge/origin support or browser compatibility.
- It does not implement agent mTLS, enrollment, revocation or key rotation.
- It does not provide at-rest encryption, backup envelope encryption or KMS.
- It is not wired into production traffic.

Production integration must use an explicit hybrid-required policy for mandatory
internal channels, inspect the actual negotiated group, and reject downgrade.
Compatibility exceptions for external clients must be separately scoped and
audited. No custom cryptographic protocol is permitted.
