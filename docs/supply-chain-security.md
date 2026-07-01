# Supply Chain Security

This blueprint implements comprehensive supply chain security — from code commit to running pod — ensuring every artifact is verified, every build is traceable, and every image is signed.

## Supply Chain Security Pipeline

```
Developer commits code
        │
        ▼
   GitHub Actions CI
        │
        ├─── Terraform lint (TFLint) + scan (Checkov)
        │
        ├─── Generate SBOM (Syft or Trivy CycloneDX)
        │         │
        │         ▼
        │    CycloneDX SBOM attached to image
        │
        ├─── Trivy scan (vulnerabilities, secrets, misconfigurations)
        │         │
        │         ▼ FAIL on CRITICAL/HIGH ──► Block build
        │
        ├─── Cosign sign (keyless with Fulcio OR key-based)
        │         │
        │         ▼
        │    Image signed & signature in ACR
        │
        ├─── SLSA Provenance (optional but impressive)
        │         │
        │         ▼
        │    Attestation bundle pushed to ACR
        │
        ▼
   Push to ACR (with trusted collection enabled)
        │
        ▼
   Gatekeeper Admission Policy verifies at deploy time:
        ├── Image is from approved registry (ACR only)
        ├── Image has valid Cosign signature
        ├── No critical/high CVEs (via Trivy results)
        └── Image tag is not :latest
        │
        ▼
   Pod running verified, signed image
```

## Supply Chain Guarantees

| Guarantee | Tool | Verification Point |
|-----------|------|-------------------|
| **Provenance** | SLSA Provenance (v1.0) | ACR trusted collection + attestation bundle |
| **Integrity** | Cosign (keyless with Fulcio) | Admission policy checks signature at deploy time |
| **Vulnerability** | Trivy (vulnerabilities, secrets, IaC misconfigs) | CI fails on CRITICAL/HIGH; SBOM attached |
| **Authorization** | Gatekeeper K8sImagePolicy | Only images from ACR with valid sig are admitted |
| **Traceability** | Git + Cosign + SBOM | Full chain: commit → build → sign → verify → run |

## SBOM (Software Bill of Materials)

Every container image is accompanied by a CycloneDX SBOM:

```bash
# Generate SBOM with Syft (preferred - more comprehensive)
syft <image> -o cyclonedx-json > sbom.json

# Or with Trivy (already in CI pipeline)
trivy image --format cyclonedx \
  --output sbom.xml \
  <image-name>
```

The SBOM is:
- Stored as a GitHub Actions artifact
- Attached to the image via ACR artifact manifest
- Scannable for license compliance (FOSSA or custom tooling)

## SLSA Provenance

SLSA (Supply-chain Levels for Software Artifacts) provides verifiable build provenance:

```yaml
# .github/workflows/slsa-provenance.yml (addition to ci.yml)
- name: Generate SLSA Provenance
  uses: slsa-framework/slsa-github-generator/.github/workflows/generator_container_slsa3.yml@v1.9.0
  with:
    image: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}
    registry: aksprodacr.azurecr.io
```

The generated provenance attestation proves:
- The image was built from a specific commit
- The build ran in the CI environment with specific parameters
- The builder identity is verifiable (GitHub OIDC)

## Cosign Keyless Signing

Uses keyless signing with Sigstore's Fulcio certificate authority — no private keys to protect:

```yaml
# In ci.yml, after Trivy passes:
- name: Install Cosign
  uses: sigstore/cosign-installer@v3.5.0
  with:
    cosign-release: 'v2.2.2'

- name: Sign image with Cosign (keyless)
  env:
    COSIGN_EXPERIMENTAL: "1"
  run: |
    cosign sign \
      --yes \
      --rekor-url https://rekor.sigstore.dev \
      ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
```

The signed image's digest is stored and verified by Gatekeeper at admission time.

## Gatekeeper Admission Verification

The `security` module deploys Gatekeeper constraints that verify:

```yaml
# K8sImagePolicy — ensures only approved, signed images run
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sImagePolicy
metadata:
  name: enforce-signed-images
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  parameters:
    approximatePrimaryKey: "..."
    images:
      - "*.azurecr.io/*"
    requireSigned: true
    attestors:
      - name: cosign
        entries:
          - keyless:
              issuer: https://token.actions.githubusercontent.com
              subject: https://github.com/your-org/aks-production-blueprint/.github/workflows/ci.yml@refs/heads/main
```

## Sign and Verify Commands

```bash
# Sign an image
cosign sign --yes \
  --rekor-url https://rekor.sigstore.dev \
  akssprodacr.azurecr.io/aks-webapp:abc123

# Verify signature
cosign verify \
  --certificate-identity-regexp "https://github.com/.*" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  akssprodacr.azurecr.io/aks-webapp:abc123

# View attestation (SBOM + provenance)
cosign attest --predicate sbom.json --type cyclonedx \
  akssprodacr.azurecr.io/aks-webapp:abc123
```

## CI Integration Summary

| CI Step | Tool | Fail Condition |
|---------|------|----------------|
| IaC lint | TFLint | Terraform syntax errors |
| IaC security | Checkov + tfsec + CodeQL | High/Critical findings |
| Container SBOM | Syft/Trivy | Always generates; stored as artifact |
| Vulnerability scan | Trivy | CRITICAL/HIGH CVEs found |
| Image signing | Cosign | Signing failure |
| OPA validation | OPA/Gatekeeper | Policy violations in manifests |
| Terraform docs | terraform-docs | Docs out of sync with code |

## Supply Chain Security ADR

See [ADR-025: Keyless Cosign Signing with Fulcio and SLSA Provenance](docs/decisions/adr-025-supply-chain-security.md) for the full rationale.
