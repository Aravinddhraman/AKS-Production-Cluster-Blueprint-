# ADR-025: Keyless Cosign Signing with Fulcio and SLSA Provenance

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Container image provenance is critical for supply chain security. We need to ensure that images running in production are the exact images built by CI, from a known commit, with verified integrity.

## Decision

We implement **keyless Cosign signing with Sigstore Fulcio** for image signing, plus **SLSA v1.0 provenance** attestation for build traceability.

## Rationale

### Keyless Cosign + Fulcio

**Pros:**
- No private keys to manage — eliminates the risk of key compromise
- Sigstore's transparency log (Rekor) provides non-repudiation
- Short-lived Fulcio certificates (minutes) signed by Sigstore CA
- Admission verification via Gatekeeper K8sImagePolicy
- Industry standard — adopted by Google, Red Hat, and CNCF projects

**Cons:**
- Requires outbound internet for OIDC authentication (can be bridged via proxy)
- Rekor transparency log is public — build metadata is visible

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Key-based Cosign** | Requires storing and managing private keys in secrets. Key rotation, storage, and recovery adds operational burden. Keyless eliminates all of this. |
| **No signing** | Rejected outright. Unsigned images are untrusted — any compromised registry could serve malicious code. |
| **Notary (Docker Content Trust)** | Deprecated in favor of Sigstore/Cosign. Notary v2 was never widely adopted. |

## Consequences

- All images pushed to ACR are automatically signed by CI pipeline
- Only signed images from approved registries run in the cluster (Gatekeeper enforces)
- SBOM (SBOM) attached as attestation to each image
- Build provenance (commit SHA, builder identity, build parameters) in SLSA attestation
- Audit trail: every signed image is logged in Rekor transparency log

## References

- [Cosign Documentation](https://docs.sigstore.dev/cosign/overview/)
- [SLSA Framework](https://slsa.dev/)
- [CNCF Software Supply Chain Security](https://www.cncf.io/blog/2023/03/14/10-best-practices-for-securing-software-supply-chains/)
