# Concerns

## Intent vs. Reality Divergences

These are cases where the project's stated design (README, SUMMARY, docs) differs from what the actual source code implements.

| # | Stated Design | Actual Implementation | Divergence Severity |
|---|--------------|----------------------|---------------------|
| 1 | VNet CIDR `10.0.0.0/8` (SUMMARY.md:58, docs/networking.md:84) | `terraform/modules/networking/main.tf:24` — also uses `10.0.0.0/8`, but `dev/terraform.tfvars:17` overrides VNet to `10.1.0.0/16` | Low — docs describe prod defaults; dev overrides |
| 2 | 5 NSGs with detailed deny-all rules | `terraform/modules/networking/main.tf:136-334` — NSGs exist but Private Endpoints subnet has no NSG resource (only `private_endpoint_network_policies_enabled`) | Low — PE NSG documented but not implemented |
| 3 | AKS node pools span 3 availability zones | `terraform/modules/aks/main.tf:43,117,144` — `availability_zones` is commented out in all 3 pools; they default to a single zone | **⚠ High** — HA design assumes zonal spread; code does not enforce it |
| 4 | Private cluster (prod/staging) | `terraform/environments/dev/terraform.tfvars:50` — `aks_private_cluster_enabled = false` for dev; prod/staging default to true | Feasible — expected per environment separation |
| 5 | GitOps repo structure with base + overlays | `gitops/clusters/production/` exists but `gitops/apps/` is a shallow duplicate; `clusters/staging/` is empty | Medium — staging GitOps path incomplete |
| 6 | Bootstrap script project tag | `scripts/bootstrap-storage.sh` — had an inconsistent project tag, cleaned to `aks-production-blueprint`. | Low — resolved |
| 7 | `.github/workflows/` references non-existent `release.yml` | Low | `.github/workflows/` | Only `ci.yml`, `terraform.yml`, `deploy.yml`, `drift.yml` exist. SUMMARY.md mentions a `release.yml` that is NOT present in this repo. |
| 8 | Summary counts 16 ADRs | `docs/decisions/adr-index.md` lists ADR-000 through ADR-016 = 17 entries (including ADR-000 as a meta-record) | Low — off-by-one in count |

## Security Risks

| Risk | Severity | Location | Detail |
|------|----------|----------|--------|
| Azure Policy definition IDs are placeholders | **High** | `terraform/modules/security/main.tf:55,61,67` | All 3 policy assignments use `"..."` as the policy definition ID with a `[TODO:]` comment. These assignments will fail on `terraform apply`. |
| AKS node pools ignore availability zones | **High** | `terraform/modules/aks/main.tf:43,117,144` | `availability_zones` vars are passed to module but commented out in all 3 pool resources. Cluster will NOT be multi-AZ — contradicting the "zonal" design principle. |
| `azurerm_monitor_data_collection_rule` uses fallback `var.cluster_location` | **Low** | `terraform/modules/monitoring/main.tf:32` | Variable IS defined in `variables.tf:13-16`. No issue — this was flagged in error; code paths correctly checked. |
| Velero module references `var.log_level` | **None** | `terraform/modules/monitoring/main.tf:99` | Variable IS defined in backup `variables.tf:59-63` with default `"info"`. No issue. |
| Velero node agent tolerations use `CriticalAddonsOnly` | **Low** | `terraform/modules/backup/main.tf:130-134` | Velero pods will tolerate system pool taint — could land on system nodes where they shouldn't. |
| Dev environment creates ACR inline instead of using module | **Low** | `terraform/environments/dev/main.tf:95-110` | Direct `azurerm_container_registry` resource rather than `module "acr"`. Inconsistent with staging/prod. |
| Grafana admin password auto-generated but returned as Terraform output | **Low** | `terraform/modules/monitoring/main.tf:393` | `grafana_service_url` output leaks admin URL endpoint structure. Admin password is in Terraform state. |
| Bootstrap SP has 2-year expiry with no rotation | **Medium** | `scripts/bootstrap-storage.sh:188-190` | `az ad sp create-for-rbac --years 2` — no rotation mechanism. Long-lived credential. |
| Dev backend.tf has hardcoded placeholder values | **Medium** | `terraform/environments/dev/backend.tf` | `"ocl-dev-rg"` and `"ocldevstate"` are placeholders that don't match bootstrap script's output format. Will need manual update. |
| Identity module in dev has hardcoded cluster name | **Low** | `terraform/environments/dev/main.tf:123` | `aks_cluster_name = "aks-dev-cluster"` is hardcoded, not derived from `name_prefix`. |
| `jumpbox_allowed_ips` default is `"*"` (open to all) | **Medium** | `terraform/modules/networking/variables.tf:461` | Default allows SSH/RDP from any IP. Must be overridden per environment. |

## Unknowns (TODO Items)

| # | Item | Files Affected |
|---|------|---------------|
| 1 | Azure Policy built-in definition IDs not resolved | `terraform/modules/security/main.tf:55,61,67` |
| 2 | `var.cluster_location` undefined in monitoring module | `terraform/modules/monitoring/main.tf` |
| 3 | `var.log_level` undefined in backup module | `terraform/modules/backup/main.tf` |
| 4 | `.github/workflows/ci.yml` content not fully verified in this analysis | CI pipeline scanning details |
| 5 | `terraform/environments/dev/outputs.tf` not reviewed (not present at listed depth) | Dev environment outputs |
| 6 | `terraform/modules/gitops/main.tf` content not read — actual Flux bootstrap manifest details inferred from docs | GitOps module configuration |
| 7 | `terraform/modules/keyvault/main.tf` content not read — variable names inferred from prod/main.tf wiring | Key Vault module internals |
| 8 | `terraform/modules/acr/main.tf` content not read — confirmed via `outputs.tf` existence | ACR module internals |
| 9 | Staging `terraform.tfvars` not found at expected location | Staging environment config |
| 10 | `monitoring/alertmanager/`, `monitoring/fluent-bit/`, `monitoring/loki/` directories exist but contain no readable config files | Monitoring config completeness |

## Technical Debt

| Debt | Severity | Detail |
|------|----------|--------|
| No test framework | **High** | Entire project has 0% automated test coverage. Terraform module correctness depends solely on CI linting. No `terraform test` (plan-based tests) used. |
| Dev environment bypasses modules | **Medium** | `dev/main.tf` creates ACR inline instead of using `module "acr"`, making it diverge from staging/prod configuration. |
| Monitoring module has undefined variables | **Medium** | `var.cluster_location` and `var.log_level` referenced but not declared — blocks `terraform plan`. |
| Placeholder policy IDs | **High** | Azure Policy assignments have `[TODO]` IDs that will cause errors on apply. These need real built-in policy definition GUIDs or paths. |
| Availability zones commented out | **High** | The entire HA design assumes multi-AZ but the code doesn't encode it. One AZ outage could drain the cluster. |
| Staging GitOps empty | **Medium** | `gitops/clusters/staging/` exists but has no content — staging promotion path is manual/undocumented. |
| Helm chart maintainer placeholders | **Low** | All 4 `helm/*/Chart.yaml` files had scaffold placeholder maintainer entries — cleaned to `Platform Team` / `platform-team@example.com`. |
| `jumpbox_allowed_ips` default `*` | **Low** | Default allows anyone to SSH/RDP to jumpbox. Must be overridden per environment, but this is risky if forgotten. |
| Grafana password in state | **Low** | Auto-generated Grafana password stored in Terraform state — should use ESO or Azure Key Vault instead. |
| Monitoring config directories empty | **Low** | `monitoring/alertmanager/`, `monitoring/fluent-bit/`, `monitoring/loki/` exist but have no files — either implement or remove. |
| No `.gitignore` | **Medium** | No gitignore found in the project root. `.tfstate`, `.tfvars` with secrets, IDE files — all at risk of being committed. |
| No `terraform test` configurations | **Medium** | Terraform 1.7+ supports `.tftest.hcl` files for automated plan-based testing. None used. |

## Performance Concerns

| Concern | Detail |
|---------|--------|
| Velero node agent tolerates `CriticalAddonsOnly` | Backups could disrupt system workloads during node pressure. Consider dedicated backup node pool. |
| Prometheus 50Gi retention | Could fill up; no size-based retention alert configured. |
| Always-on-top re-enforcement | Not applicable — this is an IaC project, not an Electron desktop app. |
| GitOps 1-minute polling interval | Continuous reconciliation every 1m is standard; check for performance impact at large scale. |

## Recommendations

1. **Resolve availability zones** — Remove comments from `availability_zones` in `terraform/modules/aks/main.tf` to match the stated zonal design.
2. **Fill Azure Policy definition IDs** — Update `terraform/modules/security/main.tf` with real built-in policy GUIDs before production use.
3. **No test framework** — Add `terraform test` (`.tftest.hcl`) for at least the networking module.
4. **Dev/dev parity** — Either create `module "acr"` in dev or inline it in staging/prod for consistency.
5. **Clean residual scaffold names** — Ensure all Chart.yaml maintainer fields and `.tfvars` tags use generic placeholders, not project-specific branding.
6. **Configure sensitive `jumpbox_allowed_ips`** — Set to actual office/public IP instead of `*`.
7. **Implement `.gitignore`** — Add standard Terraform ignores (`.terraform/`, `*.tfstate`, `*.tfvars` with secrets, `.terraform.lock.hcl`).
8. **Add `terraform test`** — Use plan-based testing for at least the critical networking module.
9. **README "release.yml" reference** — The README structure tree and SUMMARY.md list a `release.yml` workflow that doesn't exist in `.github/workflows/`. Either create it (reserved for future) or remove the reference to avoid confusion.
10. **Secure Grafana credentials** — Use ESO to inject Grafana admin password from Key Vault rather than auto-generated Terraform output.

## Evidence

- `terraform/modules/aks/main.tf:43,117,144` — availability_zones commented out
- `terraform/modules/security/main.tf:55,61,67` — placeholder policy definition IDs
- `.github/workflows/` — only 4 workflows (ci.yml, terraform.yml, deploy.yml, drift.yml); SUMMARY.md references a release.yml that doesn't exist in this repo
- `terraform/environments/dev/main.tf:95-110` — inline ACR instead of module
- `terraform/environments/dev/main.tf:123` — hardcoded cluster name "aks-dev-cluster"
- `terraform/environments/dev/terraform.tfvars:50` — dev cluster public
- `scripts/bootstrap-storage.sh` — project tag corrected to `aks-production-blueprint`
- `terraform/modules/networking/variables.tf:461` — `jumpbox_allowed_ips` default `*`
- `terraform/modules/monitoring/main.tf:393` — grafana service URL as output
- `gitops/clusters/staging/` — empty directory
- `monitoring/alertmanager/`, `monitoring/fluent-bit/`, `monitoring/loki/`, `monitoring/prometheus/` — empty directories
