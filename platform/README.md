# Golden Paths — Developer Platform Templates

This directory contains standardized templates that developers use to deploy applications on the AKS platform. These "golden paths" ensure consistency, security, and best practices without requiring deep Kubernetes expertise.

## Templates

| Template | Purpose | Audience |
|----------|---------|----------|
| `helm-chart-template/` | Standardized Helm chart structure for new services | Developers |
| `ci-pipeline-template/` | Reusable GitHub Actions workflow for CI/CD | Developers |
| `dockerfile-template/` | Multi-stage, non-root, distroless Dockerfile | Developers |
| `deployment-checklist.md` | What developers must provide for platform review | Platform Team |

## How Developers Use Golden Paths

1. **Fork** the appropriate template from `platform/golden-paths/`
2. **Customize** values for their service (name, image, resources, secrets)
3. **Submit** a PR to the GitOps repo
4. **Platform team reviews** the PR (automated checks + human review)
5. **FluxCD deploys** the change to the target environment

No direct kubectl, no cluster credentials needed by developers.

## Golden Path Principles

- **Convention over configuration** — templates have sensible defaults
- **Security by default** — non-root containers, resource limits, read-only filesystem
- **Observability built-in** — Prometheus metrics, structured logging, health probes
- **Progressive delivery ready** — canary/blue-green annotations pre-configured

## Developer Checklist

See `deployment-checklist.md` for the complete list of what developers must provide.
