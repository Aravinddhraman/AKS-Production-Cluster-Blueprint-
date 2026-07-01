# Reusable CI Pipeline Template

This is the golden-path GitHub Actions workflow template for building, scanning,
signing, and deploying container images. It enforces the platform's supply chain
security requirements.

## Usage

Create `.github/workflows/ci-<service-name>.yml` in your service repository:

```yaml
name: CI — <service-name>

on:
  push:
    branches: [main]
    paths:
      - "applications/<service-name>/**"
  pull_request:
    branches: [main]
    paths:
      - "applications/<service-name>/**"

jobs:
  lint:
    uses: ./.github/workflows/platform-lint.yml
    with:
      terraform_dir: "terraform/environments/prod"

  build-and-push:
    uses: ./.github/workflows/platform-build.yml
    with:
      service_name: <service-name>
      dockerfile: "applications/<service-name>/Dockerfile"

  security-scan:
    needs: build-and-push
    uses: ./.github/workflows/platform-security-scan.yml
    with:
      image: ${{ needs.build-and-push.outputs.image }}

  deploy:
    needs: security-scan
    if: github.ref == 'refs/heads/main'
    uses: ./.github/workflows/platform-deploy.yml
    with:
      environment: production
      service_name: <service-name>
```

## Pipeline Stages

| Stage | Tool | Purpose |
|-------|------|---------|
| Lint | TFLint, Checkov | IaC syntax and security |
| Build | Docker Buildx | Multi-arch image build |
| Scan | Trivy, Syft | Vulnerability scan + SBOM |
| Sign | Cosign | Keyless image signing |
| Deploy | FluxCD (via GitOps commit) | GitOps-driven deployment |
| Verify | Smoke test | Post-deployment validation |
