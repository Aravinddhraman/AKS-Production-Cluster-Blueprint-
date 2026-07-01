# Deployment Checklist

Use this checklist when deploying a new application via the platform's golden paths.

## Before You Start

- [ ] Service name follows naming convention: `<team>-<service>` (lowercase, hyphens)
- [ ] Container image is built and pushed to ACR
- [ ] Image has passed Trivy scan (no CRITICAL/HIGH vulnerabilities)
- [ ] Image is signed with Cosign
- [ ] Application has health endpoints: `/healthz` (liveness), `/readyz` (readiness)

## Required Information

| Item | Example | Notes |
|------|---------|-------|
| Service name | `payments-api` | Must match Docker image name |
| Team | `platform` | Used for RBAC and cost allocation |
| Environment | `production` | Determines resource sizing |
| Replica count | `3` (prod), `1` (dev) | Per environment |
| CPU request/limit | `100m` / `500m` | Must be set — Gatekeeper enforces |
| Memory request/limit | `128Mi` / `512Mi` | Must be set — Gatekeeper enforces |
| Port | `8080` | Container listening port |
| Ingress host | `api.contoso.com` | DNS-managed by platform team |
| Secrets needed | `db-connection-string` | From Key Vault via ESO |
| External dependencies | Azure SQL, Redis | Must have private endpoint access |

## Security Requirements

- [ ] Container runs as non-root user (UID 1000+)
- [ ] File system is read-only (`readOnlyRootFilesystem: true`)
- [ ] No `latest` image tag (specific version or SHA)
- [ ] Resource limits are defined (CPU and memory)
- [ ] Network policy allows only required ingress/egress
- [ ] PodDisruptionBudget defined (minAvailable: 1)

## Observability Requirements

- [ ] Prometheus metrics endpoint exposed (`/metrics`)
- [ ] Structured (JSON) logging to stdout
- [ ] Health check endpoints implemented (`/healthz`, `/readyz`)
- [ ] Request tracing headers propagated (OpenTelemetry SDK or B3)

## Submission

1. Create a PR to the GitOps repository
2. Update the app's HelmRelease and values in the appropriate overlay
3. Request review from `@platform-team`
4. Automated checks will run:
   - TFLint + Checkov (if Terraform changes)
   - OPA validation (if policy changes)
   - Kubeconform (YAML schema validation)
5. After approval, FluxCD deploys automatically

## Platform Team Review Criteria

- Resource requests/limits are reasonable for the workload
- Network policy doesn't open unnecessary ports
- Secrets reference existing Key Vault entries
- Ingress host doesn't conflict with existing routes
- Cost impact is within team budget
