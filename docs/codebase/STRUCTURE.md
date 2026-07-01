# Structure

## Top-Level Directory Layout

```
AKS Production Cluster Blueprint — Full Plan/
├── README.md                         # Main entry point: quick start, architecture, stack
├── SUMMARY.md                        # Complete project overview, interview talking points
├── docs/                             # User-facing documentation
│   ├── architecture.md               # System architecture, Mermaid diagrams, component map
│   ├── networking.md                 # VNet design, private endpoints, DNS, Calico policies
│   ├── security.md                   # Workload Identity, Azure Policy, Gatekeeper, image scanning
│   ├── gitops.md                     # FluxCD workflow, Kustomize, promotion, drift detection
│   ├── monitoring.md                 # Observability pillars, alerts, tracing, SLOs
│   ├── codebase/                     # Codebase knowledge docs (this directory)
│   │   ├── STACK.md
│   │   ├── STRUCTURE.md
│   │   ├── ARCHITECTURE.md
│   │   ├── CONVENTIONS.md
│   │   ├── INTEGRATIONS.md
│   │   ├── TESTING.md
│   │   └── CONCERNS.md
│   ├── runbooks/
│   │   ├── disaster-recovery.md      # Velero backup/restore, RPO/RTO, recovery steps
│   │   └── incident-response.md      # APM, log analysis, escalation
│   └── decisions/
│       └── adr-index.md              # 16 Architecture Decision Records
├── terraform/                        # All infrastructure as code
│   ├── bootstrap/                    # Remote state infrastructure (run once)
│   │   ├── main.tf                   # Storage account, Key Vault, SP for CI
│   │   └── README.md                 # Bootstrap instructions
│   ├── environments/                 # Per-environment configs
│   │   ├── dev/
│   │   │   ├── main.tf               # Dev wiring: networking, ACR, AKS, monitoring, GitOps, backup
│   │   │   ├── backend.tf            # Remote state backend config
│   │   │   ├── variables.tf          # Dev variable defaults
│   │   │   ├── terraform.tfvars      # Dev-specific values (public cluster, Standard SKUs)
│   │   │   └── outputs.tf            # Dev outputs
│   │   ├── staging/
│   │   │   ├── main.tf               # Staging wiring (private cluster, Premium SKUs)
│   │   │   ├── variables.tf          # Staging variable defaults
│   │   │   ├── outputs.tf            # Staging outputs
│   │   │   └── terraform.tfvars      # Staging-specific values
│   │   └── prod/
│   │       ├── main.tf               # Production wiring (all modules, private, zonal, Premium)
│   │       ├── variables.tf          # Prod variable definitions (389 lines)
│   │       ├── outputs.tf            # Prod outputs
│   │       └── terraform.tfvars      # Prod-specific values (private, Premium, zonal)
│   └── modules/                      # Reusable Terraform modules
│       ├── networking/               # VNet, subnets (5), NSGs (4), route table, private DNS
│       ├── acr/                      # Azure Container Registry with private endpoint
│       ├── keyvault/                 # Key Vault with RBAC, private endpoint, secrets
│       ├── identity/                 # User-assigned MI + federated credential (Workload Identity)
│       ├── aks/                      # AKS cluster, 3 node pools (system/user/spot)
│       ├── security/                 # Azure Policy + Gatekeeper (OPA) + ConstraintTemplates
│       ├── monitoring/               # Log Analytics + Prometheus (55.5.0) + Grafana
│       ├── gitops/                   # FluxCD (2.2.0) Helm release + GitRepository/Kustomization
│       └── backup/                   # Velero (5.2.0) + Blob Storage backup target
├── helm/                              # Custom Helm chart wrappers
│   ├── ingress/                       # NGINX Ingress Controller (Chart.yaml, values.yaml)
│   ├── cert-manager/                  # cert-manager (1.16) + ClusterIssuer configs
│   ├── external-secrets/              # ESO (0.10.2) + Azure Key Vault provider
│   ├── monitoring/                    # kube-prometheus-stack wrapper with 20+ alert rules
│   └── app-chart/                     # Reusable app chart (deployment, svc, hpa, pdb, configmap, sa)
├── gitops/                            # GitOps repository structure (FluxCD + Kustomize)
│   ├── clusters/
│   │   └── production/
│   │       ├── flux-system/           # FluxCD config (gotk-sync.yaml, gotk-values.yaml)
│   │       ├── helm/                  # HelmRepositories + HelmReleases (4 releases)
│   │       │   ├── kustomization.yaml
│   │       │   ├── helmrepository-*.yaml  # nginx, cert-manager, ESO, prometheus
│   │       │   ├── helmrelease-*.yaml     # 4 production HelmReleases
│   │       │   └── charts/app-chart/       # App chart with full templates
│   │       ├── infrastructure/        # cert-manager issuers, ESO secret stores
│   │       ├── applications/          # Base + overlays (production/staging)
│   │       │   ├── base/              # namespace, helmrelease, configmap, ingress
│   │       │   └── overlays/
│   │       │       ├── production/   # Scale=3, higher resources, ESO integration
│   │       │       └── staging/      # Scale=1, debug mode
│   │       └── secrets/               # Sensitive Helm values (cert-manager, ESO, prometheus)
│   └── apps/                          # Additional app overlays
│       ├── base/
│       └── overlays/
│           ├── production/
│           └── staging/
├── monitoring/                        # Monitoring config files
│   ├── prometheus/                    # Scrape configs, recording rules (scaffolded)
│   ├── grafana/dashboards/            # Provisioned dashboards (scaffolded)
│   ├── alertmanager/                  # Alert routing, receivers (scaffolded)
│   ├── fluent-bit/                    # Log collection config (scaffolded)
│   └── loki/                          # Log aggregation config (scaffolded)
├── security/                          # Security policy files
│   ├── gatekeeper/                    # ConstraintTemplates + Constraints (also in Terraform)
│   └── policies/                      # Custom Azure Policy definitions (scaffolded)
├── scripts/                           # Shell automation scripts
│   ├── bootstrap-storage.sh           # Creates RG, storage, KV, SP for TF state
│   ├── install-tools.sh               # Installs Azure CLI, Terraform, kubectl, Helm, Flux
│   └── smoke-test.sh                  # Post-deployment validation (10 checks)
├── .github/workflows/                 # GitHub Actions CI/CD
│   ├── ci.yml                         # Lint, build, scan (Trivy/Checkov), sign (Cosign), SBOM
│   ├── terraform.yml                  # Plan on PR, apply to dev/staging/prod on merge
│   ├── deploy.yml                     # Manual dispatch: update GitOps repo, smoke tests
│   ├── drift.yml                      # Nightly (2 AM UTC): terraform plan, open GH issue
│   ├── dotnet-sdk-workflow.yml        # .NET SDK build workflow (additional)
│   ├── executors.yml                  # Executor management workflow (additional)
│   └── release.yml                    # Build & release process (additional workflows exist)
└── docs/                              # User-facing docs (described above)
```

## Entry Points

| Entry | File(s) | Role |
|-------|---------|------|
| Bootstrap | `scripts/bootstrap-storage.sh` | Creates Terraform remote state infrastructure |
| Dev deploy | `terraform/environments/dev/main.tf` | Provisions dev AKS cluster with all modules |
| Staging deploy | `terraform/environments/staging/main.tf` | Provisions staging (private cluster) |
| Prod deploy | `terraform/environments/prod/main.tf` | Provisions production (private, zonal, Premium) |
| Tool install | `scripts/install-tools.sh` | Installs Azure CLI, Terraform, kubectl, Helm, Flux |
| Validation | `scripts/smoke-test.sh` | Post-deployment validation suite |
| GitOps bootstrap | `gitops/clusters/production/flux-system/gotk-sync.yaml` | FluxCD bootstrap configuration |
| CI pipeline | `.github/workflows/ci.yml` | Image build, scan, sign, push to ACR |
| IaC pipeline | `.github/workflows/terraform.yml` | Terraform plan/apply per environment |

## Key Files by Concern

| Concern | Primary Files |
|---------|--------------|
| Remote state setup | `terraform/bootstrap/main.tf` |
| VNet + subnets + NSGs | `terraform/modules/networking/main.tf` |
| AKS cluster + node pools | `terraform/modules/aks/main.tf` |
| Workload Identity (OIDC) | `terraform/modules/identity/main.tf` |
| Key Vault | `terraform/modules/keyvault/main.tf` |
| ACR | `terraform/modules/acr/main.tf` |
| Azure Policy + Gatekeeper | `terraform/modules/security/main.tf` |
| Monitoring (Prometheus/Grafana) | `terraform/modules/monitoring/main.tf` |
| FluxCD bootstrap | `terraform/modules/gitops/main.tf` |
| Velero backups | `terraform/modules/backup/main.tf` |
| NGINX Ingress config | `helm/ingress/values.yaml`, `gitops/**/helmrelease-ingress-nginx.yaml` |
| cert-manager config | `helm/cert-manager/values.yaml`, `gitops/**/helmrelease-cert-manager.yaml` |
| ESO config | `helm/external-secrets/values.yaml`, `gitops/**/helmrelease-external-secrets.yaml` |
| Prometheus alerts | `helm/monitoring/values.yaml`, `terraform/modules/monitoring/main.tf:205-309` |
| App Helm chart | `gitops/**/charts/app-chart/templates/` |
| Smoke tests | `scripts/smoke-test.sh` |
| ADRs | `docs/decisions/adr-index.md` |

## File Count & Scale

| Category | File Count | Notes |
|----------|-----------|-------|
| Terraform modules | 33 `.tf` files | 10 modules + 3 environments + bootstrap |
| Helm charts | 10 chart files | 5 local charts with values + templates |
| GitOps manifests | 30 YAML files | FluxCD, HelmReleases, Kustomize, applications |
| Shell scripts | 3 files | Bootstrap, install, smoke-test |
| GitHub Actions | 4 workflows | CI, Terraform, Deploy, Drift |
| Documentation | 10+ markdown files | Architecture, networking, security, GitOps, monitoring, runbooks, ADRs |
| Total source files | 89+ | Per SUMMARY.md |

## Evidence

- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\terraform/` — all module, environment, and bootstrap files
- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\helm/` — 5 local Helm chart directories
- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\gitops/` — 30+ GitOps manifest files
- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\scripts/` — 3 bash scripts
- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\.github/workflows/` — 4 YAML workflows
- `C:\Temp\AKS Production Cluster Blueprint — Full Plan\docs/` — documentation suite
- `SUMMARY.md:3-5` — MVP COMPLETE, 89+ files, project metadata
