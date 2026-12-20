# Security baseline findings

**Evidence date:** 2026-12-20  
**Source:** GitHub Actions run 50668867178, dependency/filesystem scan on the current Go/Next.js baseline.  
**Status:** Findings require remediation; this document is not a claim that the repository is secure.

## Frontend dependency findings

The committed Bun lockfile resolved Next.js to 15.5.27 while `package.json` allowed `^15.4.9`. The Trivy scan reported:

- **Critical:** GHSA-2464-fhr4-w9xw, Next.js unauthenticated remote code execution; fixed version reported as 15.5.28.
- **High:** CVE-2026-94482, Next.js denial of service via crafted requests; the scan output did not provide a fixed version.
- **Medium:** CVE-2026-119346, CVE-2026-119347 and CVE-2026-119348; fixed releases reported as 15.5.29 / 16.4.5 depending on branch.
- **High:** `ws` 8.22.0, CVE-2026-140009; fixed version reported as 8.23.0.
- **Additional:** `uuid` 9.0.1, CVE-2026-41907; fixed releases reported as 11.1.1, 12.0.1 and 13.0.1.

Remediation:
1. Update Next.js and `eslint-config-next` to a mutually compatible patched release.
2. Regenerate and commit `bun.lock` with Bun; do not hand-edit integrity hashes.
3. Resolve `ws` and `uuid` through their parent dependency or a reviewed override.
4. Run frontend lint/build, E2E and Trivy again before merge.

## Go dependency findings

The current Go module baseline includes:
- `github.com/docker/docker v27.1.1+incompatible`
- `golang.org/x/crypto v0.28.0`

Trivy reported multiple advisories affecting these packages, including CVE-2026-33997 for Docker/Moby (fixed version reported as 29.3.1) and multiple `golang.org/x/crypto` SSH / agent issues. The scan included CVE-2024-45337, CVE-2025-22869, CVE-2025-47913, CVE-2025-47914, CVE-2025-58181 and several 2026 advisories.

Remediation:
1. Upgrade `golang.org/x/crypto` to a current patched release and run all Go tests, vet and agent security tests.
2. Evaluate Docker SDK migration separately. The reported fix is a major-version jump; confirm module path/API compatibility and daemon API compatibility before changing it.
3. Do not suppress findings or claim fixed status based only on a version edit; rerun govulncheck and Trivy.

## CI interpretation

In the inspected run, `govulncheck` completed successfully, but Trivy printed vulnerable package findings. The dependency job failed later because systemd unit validation checked host executable paths that were absent on the runner. Thus, a passing govulncheck step did not mean the complete dependency tree was free of advisories.

The existing Trivy command does not set an explicit failure threshold for vulnerabilities. After the findings above are remediated, change the gate to fail on unresolved Critical and High findings while retaining a deliberate, reviewed exception process for findings without fixes.

## Tracking

- [ ] Patch Next.js to a compatible fixed release and regenerate `bun.lock`.
- [ ] Resolve vulnerable `ws` and `uuid` versions.
- [ ] Upgrade `golang.org/x/crypto` and verify.
- [ ] Review Docker SDK v29 migration path and compatibility.
- [ ] Make CI fail on unresolved Critical/High Trivy findings after remediation.
- [ ] Re-run all scans and attach the resulting evidence to the remediation PR.
