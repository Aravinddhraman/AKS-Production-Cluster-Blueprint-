# Testing

## Test Framework

**No automated test framework is configured.** There are zero unit tests, integration tests, or end-to-end tests in this project. No `__tests__`, `test/`, `tests/`, `.spec.ts`, or `.test.ts` directories exist.

There is also no lint/format enforcement (no ESLint, Prettier, or editorconfig). Terraform validation is done via TFLint and Checkov in CI, but not locally.

## Test-Adjacent Validation

| Tool | Purpose | Where Configured |
|------|---------|-----------------|
| `terraform validate` | Compile-time Terraform syntax check | `.github/workflows/terraform.yml` |
| `TFLint` | Terraform linting (naming, best practices) | `.github/workflows/ci.yml` |
| `Checkov` | IaC security scanning | `.github/workflows/ci.yml` |
| `Trivy` | Container image vulnerability scanning | `.github/workflows/ci.yml` |
| `Cosign` | Image signing (supply chain verification) | `.github/workflows/ci.yml` |
| Smoke test script | Post-deployment validation (10 checks) | `scripts/smoke-test.sh` |

## Smoke Tests (Post-Deployment Validation)

Verified from `scripts/smoke-test.sh`:

| # | Test | What It Checks | Pass Criteria |
|---|------|---------------|--------------|
| 1 | Cluster connectivity | `kubectl cluster-info` succeeds | Can reach API server |
| 2 | Node health | All nodes in `Ready` state | `READY_NODES == TOTAL_NODES` |
| 3 | Core namespaces | `kube-system`, `kube-public`, `kube-node-lease` exist | All present |
| 4 | System pods | CoreDNS pods running | Status = `Running` |
| 5 | System node taints | `CriticalAddonsOnly` taint present | `grep` finds taint |
| 6 | FluxCD installation | `flux-system` namespace + pods running | Namespace exists, pods running |
| 7 | Monitoring stack | `monitoring` namespace exists, Prometheus + Grafana pods running | Both running |
| 8 | Ingress controller | `ingress-nginx` namespace, pods, external IP | Namespace + running pods + external IP |
| 9 | Application namespace | Target namespace (default: `app`) exists | Namespace exists |
| 10 | Test pod creation | Creates + runs alpine pod, deletes it | Pod completes successfully |

**Usage:** `./scripts/smoke-test.sh -c <kubeconfig_path> [-n <namespace>]`

## CI/CD Validation Pipeline

Verified from `.github/workflows/ci.yml` and `terraform.yml`:

### CI Pipeline (`ci.yml`)

| Step | Tool | What It Validates |
|------|------|-------------------|
| Checkout code | actions/checkout | Source code fetched |
| Setup Node 20 | actions/setup-node | Node.js runtime |
| Install dependencies | npm ci | Dependencies installed |
| Terraform lint | TFLint | IaC naming + best practices |
| IaC scan | Checkov | Security issues in Terraform |
| Docker build | Docker | Image compiles |
| Vulnerability scan | Trivy | CRITICAL/HIGH CVEs fail the build |
| SBOM generation | Trivy CycloneDX | Software Bill of Materials |
| Sign image | Cosign | Cryptographic signing |
| Push to ACR | Docker push | Image available in registry |

### Terraform Pipeline (`terraform.yml`)

| Step | What It Validates |
|------|-------------------|
| PR trigger | `terraform init`, `terraform validate`, `terraform plan` |
| Merge to main | `terraform apply` to dev/staging/prod (matrix) |

### Drift Detection (`drift.yml`)

| Step | What It Validates |
|------|-------------------|
| Nightly cron (2 AM UTC) | `terraform plan` against live state |
| If drift detected | Open GitHub issue with plan output |

### Manual Deploy (`deploy.yml`)

| Step | What It Validates |
|------|-------------------|
| Manual dispatch | Update image tag in GitOps repo |
| Smoke tests | Run smoke-test.sh post-deployment |

## Manual Testing Checklist (Documented)

Per project documentation, manual testing includes:
1. First-run flow: onboarding wizard → API key config → overlay shows
2. Cluster connectivity: `kubectl cluster-info`
3. Node readiness: `kubectl get nodes`
4. Core pod status: `kubectl get pods -n kube-system`
5. FluxCD sync: `flux check`, `flux get kustomizations`
6. Monitoring stack: Prometheus/Grafana accessible
7. Ingress: External IP assigned, HTTP/HTTPS works
8. Workload Identity: Pod can pull from ACR without secret
9. Key Vault access: ESO syncs secrets into namespace
10. Firewall rules: NSG rules block unauthorized access

## Known Testing Gaps

| Gap | Area | Risk |
|-----|------|------|
| No unit tests | Terraform modules | Cannot verify module outputs match expectations without running `terraform apply` |
| No contract tests | GitOps manifests | Cannot verify Kustomize overlays produce valid manifests without `kubectl apply --dry-run` |
| No integration tests | End-to-end pipeline | Cannot verify CI → deploy → GitOps → cluster flow without real Azure subscription |
| No security regression tests | Gatekeeper constraints | Cannot verify constraints block violations without deploying to real cluster |
| No infrastructure drift tests (automated) | Drift detection | Manual drift.yml can fail silently if GitHub Actions issues arise |
| Smoke test only validates happy path | Post-deployment | Does not test failure scenarios (node loss, network partition) |
| No performance/load tests | Monitoring stack | Cannot validate Prometheus retention/Grafana dashboard load at scale |

## Evidence

- `scripts/smoke-test.sh` — 10 post-deployment validation checks
- `.github/workflows/ci.yml` — TFLint, Checkov, Trivy, Cosign pipeline
- `.github/workflows/terraform.yml` — plan/apply per environment
- `.github/workflows/drift.yml` — nightly drift detection
- `package.json` — no test scripts defined (package.json not present; confirmed by absence of test directory)
- No `__tests__/`, `test/`, `tests/`, `.test.`, `.spec.` files or directories in project
