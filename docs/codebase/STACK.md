# Stack

## Infrastructure & Platform

| Layer | Technology | Version | Source |
|-------|-----------|---------|--------|
| Cloud provider | Microsoft Azure | — | All terraform/ |
| Kubernetes | AKS | 1.30 | `terraform/modules/aks/variables.tf:199` |
| Networking | Azure CNI + Calico | — | `terraform/modules/aks/main.tf:63-64` |
| Container registry | Azure Container Registry | Standard/Premium SKU | `terraform/modules/acr/main.tf` |
| Secrets store | Azure Key Vault | Standard/Premium SKU | `terraform/modules/keyvault/main.tf` |

## IaC & Automation

| Layer | Technology | Version | Source |
|-------|-----------|---------|--------|
| IaC language | Terraform (HCL) | >= 1.7 | `terraform/**/*.tf` |
| Azure provider | `hashicorp/azurerm` | >= 4.14.0 | All `terraform { required_providers }` blocks |
| Azure AD provider | `hashicorp/azuread` | >= 3.0.0 | `terraform/modules/identity/main.tf:8-10` |
| Helm provider | `hashicorp/helm` | >= 2.12 | `terraform/modules/monitoring/main.tf:9-10` |
| Kubernetes provider | `hashicorp/kubernetes` | >= 2.30 | `terraform/modules/monitoring/main.tf:12-14` |
| Random provider | `hashicorp/random` | >= 3.6.0 | `terraform/bootstrap/main.tf:8-10` |
| Shell tooling | Bash (portable) | — | `scripts/*.sh` |
| CI/CD | GitHub Actions | — | `.github/workflows/*.yml` |

## Kubernetes Addons (Helm-managed via Terraform or GitOps)

| Component | Version | Install Method | Source |
|-----------|---------|---------------|--------|
| FluxCD | 2.2.0 | Helm (Terraform `helm_release`) | `terraform/modules/gitops/main.tf` |
| NGINX Ingress Controller | 4.10.0 | Helm (GitOps `HelmRelease`) | `gitops/**/helmrelease-ingress-nginx.yaml` |
| cert-manager | 1.16 | Helm (GitOps `HelmRelease`) | `gitops/**/helmrelease-cert-manager.yaml` |
| External Secrets Operator | 0.10.2 | Helm (GitOps `HelmRelease`) | `gitops/**/helmrelease-external-secrets.yaml` |
| kube-prometheus-stack | 55.5.0 | Helm (Terraform `helm_release`) | `terraform/modules/monitoring/main.tf:112` |
| Gatekeeper (OPA) | 3.16 | Helm (Terraform `helm_release`) | `terraform/modules/security/main.tf:86` |
| Velero | 5.2.0 | Helm (Terraform `helm_release`) | `terraform/modules/backup/main.tf:86` |

## Custom Helm Charts (local)

| Chart | Directory | Purpose |
|-------|-----------|---------|
| Ingress | `helm/ingress/` | NGINX Ingress Controller values wrapper |
| cert-manager | `helm/cert-manager/` | ClusterIssuer configurations |
| external-secrets | `helm/external-secrets/` | ESO with Azure Key Vault provider |
| Monitoring | `helm/monitoring/` | kube-prometheus-stack wrapper with alert rules |
| App chart | `gitops/**/charts/app-chart/` | Reusable deployment, service, HPA, PDB |

## GitOps & Delivery

| Component | Tool | Version |
|-----------|------|---------|
| GitOps engine | FluxCD v2 | 2.2.0 |
| Overlay strategy | Kustomize | Built into FluxCD |
| Image automation | Flux Image Update Controller | Part of FluxCD v2 |
| CI pipelines | GitHub Actions | — |
| Pipeline tools | TFLint, Checkov, Trivy, Cosign | — |

## Project Metadata

| Property | Value |
|----------|-------|
| Project name | AKS Production Cluster Blueprint |
| Project tag | `aks-production-blueprint` |
| Default region | `eastus` |
| Auth model | Workload Identity (OIDC federation), no service account keys |
| State backend | Azure Blob Storage (remote state via `azurerm` backend) |

## Evidence

- `terraform/bootstrap/main.tf:7-11` — Terraform provider requirements
- `terraform/modules/aks/variables.tf:199` — Kubernetes version 1.30
- `terraform/modules/aks/main.tf:63-64` — Azure CNI + Calico network plugin/policy
- `terraform/modules/monitoring/main.tf:112` — kube-prometheus-stack version 55.5.0
- `terraform/modules/security/main.tf:86` — Gatekeeper version 3.16
- `terraform/modules/backup/main.tf:86` — Velero version 5.2.0
- `terraform/modules/identity/main.tf:8-10` — Azure AD provider >= 3.0.0
- `terraform/environments/prod/variables.tf:378-379` — Flux version 2.2.0
- `.github/workflows/ci.yml` — GitHub Actions CI pipeline
- `SUMMARY.md:299-316` — Technology stack table
