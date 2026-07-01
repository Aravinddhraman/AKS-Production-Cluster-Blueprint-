# Integrations

## Azure Services (Azure Provider)

These are the Azure services directly provisioned and managed via Terraform `azurerm` provider.

| Azure Service | Terraform Resource | Module | Purpose |
|--------------|-------------------|--------|---------|
| Resource Group | `azurerm_resource_group` | All environments | Container for all Azure resources |
| Virtual Network | `azurerm_virtual_network` | `networking` | 10.0.0.0/8 address space |
| Subnets (5) | `azurerm_subnet` | `networking` | System, workload, ingress, endpoints, jumpbox |
| NSGs (4) | `azurerm_network_security_group` | `networking` | Network-level firewall rules |
| Private DNS Zones (4) | `azurerm_private_dns_zone` | `networking` | KV, ACR, Blob, SQL private resolution |
| Route Table | `azurerm_route_table` | `networking` | Default route to internet |
| AKS Cluster | `azurerm_kubernetes_cluster` | `aks` | Kubernetes 1.30 |
| Node Pools (3) | `azurerm_kubernetes_cluster_node_pool` | `aks` | System, user, spot |
| ACR | `azurerm_container_registry` | `acr` (or inline in dev) | Container image registry |
| Key Vault | `azurerm_key_vault` | `keyvault` | Secrets store with RBAC |
| User-Assigned Managed Identity | `azurerm_user_assigned_identity` | `identity` | Workload Identity |
| Federated Credential | `azurerm_federated_identity_credential` | `identity` | OIDC link between K8s SA and Azure MI |
| Storage Account (state) | `azurerm_storage_account` | `bootstrap` | Terraform remote state |
| Storage Account (backup) | `azurerm_storage_account` | `backup` | Velero backup target |
| Storage Container | `azurerm_storage_container` | `bootstrap`, `backup` | TF state container, Velero container |
| Log Analytics Workspace | `azurerm_log_analytics_workspace` | `monitoring` | Logs + metrics ingestion |
| Data Collection Rule | `azurerm_monitor_data_collection_rule` | `monitoring` | Container Insights pipeline |
| Role Assignments (4+) | `azurerm_role_assignment` | `identity`, `bootstrap` | AcrPull, KV Secrets User, Storage Blob Data Contributor |
| Key Vault Secret (SP) | `azurerm_key_vault_secret` | `bootstrap` | Stores CI service principal secret |
| Storage Blob (credentials) | `azurerm_storage_blob` | `backup` | Velero credentials file |
| Private Endpoints | `azurerm_private_endpoint` | `networking`, `keyvault` | Private connectivity for KV |

### Role Assignments Table

| Assignment | Role | Scope | Module |
|-----------|------|-------|--------|
| SP → Storage account | Storage Blob Data Contributor | TF state storage account | `bootstrap` |
| SP → Key Vault | Key Vault Secrets User | TF state Key Vault | `bootstrap` |
| Workload MI → ACR | AcrPull | ACR resource ID | `identity` |
| Workload MI → Key Vault | Key Vault Secrets User | Key Vault ID | `identity` |
| Workload MI → App Config | App Configuration Data Reader | App Config (optional) | `identity` |
| Current user → Key Vault | Key Vault Administrator | TF state Key Vault | `bootstrap` |

## Non-Azure Providers

| Provider | Version | Purpose | Source |
|----------|---------|---------|--------|
| `hashicorp/azurerm` | >= 4.14.0 | Primary Azure provider for all Azure resources | All `.tf` files |
| `hashicorp/azuread` | >= 3.0.0 | Azure AD service principal creation, federated credentials | `terraform/modules/identity/main.tf` |
| `hashicorp/helm` | >= 2.12.0 | Deploys Helm charts: Prometheus, Gatekeeper, Velero | `terraform/modules/monitoring`, `security`, `backup`, `gitops` |
| `hashicorp/kubernetes` | >= 2.30.0 | Deploys raw Kubernetes manifests: PrometheusRule, Grafana dashboard, backup Schedule | `terraform/modules/monitoring`, `backup`, `security` |
| `hashicorp/random` | >= 3.6.0 | Random password generation for Grafana admin | `terraform/bootstrap/main.tf` |

## Helm Charts (Upstream)

| Chart | Repository | Version | Release Name | Namespace | Source |
|-------|-----------|---------|-------------|-----------|--------|
| kube-prometheus-stack | prometheus-community | 55.5.0 | `prometheus` | `monitoring` | `terraform/modules/monitoring/main.tf:112` |
| Gatekeeper | open-policy-agent | 3.16 | `gatekeeper` | `gatekeeper-system` | `terraform/modules/security/main.tf:82` |
| Velero | vmware-tanzu | 5.2.0 | `velero` | `velero` | `terraform/modules/backup/main.tf:83` |
| NGINX Ingress Controller | ingress-nginx | 4.10.0 | `ingress-nginx` | `ingress-nginx` | `gitops/**/helmrelease-ingress-nginx.yaml` |
| cert-manager | jetstack | 1.16 | `cert-manager` | `cert-manager` | `gitops/**/helmrelease-cert-manager.yaml` |
| External Secrets Operator | external-secrets | 0.10.2 | `external-secrets` | `external-secrets` | `gitops/**/helmrelease-external-secrets.yaml` |

## GitHub Actions Integration

| Workflow | Trigger | Purpose | External Actions Used |
|----------|---------|---------|---------------------|
| `ci.yml` | Push to main, PRs | Lint (TFLint, Checkov), Docker build, Trivy scan, SBOM, Cosign sign | `aquasecurity/trivy-action` |
| `terraform.yml` | PR / main merge | Terraform init/validate/plan (PR), apply dev/staging/prod (merge) | — |
| `deploy.yml` | Manual dispatch | Update GitOps repo image tag → FluxCD picks up → smoke tests | — |
| `drift.yml` | Cron (daily 2 AM UTC) | `terraform plan` → if drift found → open GitHub issue | — |

## External CLI Tool Dependencies

| Tool | Version | Purpose | Install Script |
|------|---------|---------|---------------|
| Azure CLI | >= 2.50 | Azure authentication, resource management | `scripts/install-tools.sh` |
| Terraform | >= 1.7 | Infrastructure provisioning | `scripts/install-tools.sh` |
| kubectl | >= 1.28 | Kubernetes cluster interaction | `scripts/install-tools.sh` |
| Helm | >= 3.14 | Chart management | `scripts/install-tools.sh` |
| FluxCD CLI | >= 2.x | GitOps bootstrap | `scripts/install-tools.sh` |
| k9s | Optional | Kubernetes UI | Manual download (referenced in install script) |

## Git Repository Integration

| Repository | Role | Management |
|-----------|------|-----------|
| GitOps repository | Single source of truth for cluster desired state | FluxCD watches this repo continuously |
| Infrastructure repo (this repo) | Contains Terraform, Helm, GitOps manifests, docs | GitHub Actions CI/CD |

## Azure Policy Definitions (Referenced)

| Policy | Built-in ID | Effect | Source |
|--------|------------|--------|--------|
| Deny privileged containers | `[TODO: fill built-in definition ID]` | Deny | `terraform/modules/security/main.tf:55` |
| Deny `:latest` image tag | `[TODO: fill built-in definition ID]` | Deny | `terraform/modules/security/main.tf:61` |
| Require resource limits | `[TODO: fill built-in definition ID]` | Deny | `terraform/modules/security/main.tf:67` |

## Azure AD Integration

| Entity | Role | Source |
|--------|------|--------|
| Service Principal (`sp-terraform-{location}`) | CI/CD Terraform authentication | `terraform/bootstrap/main.tf:101-102` |
| User-assigned Managed Identity (`{prefix}-workload-identity`) | Workload Identity for pods | `terraform/modules/identity/main.tf:31` |
| OIDC Issuer | Trusted issuer for federated credentials | `terraform/modules/aks/main.tf:73-74` |
| AAD Admin Group | Cluster RBAC admin access | `terraform/modules/aks/main.tf:82` |

## CI/CD Pipeline Data Flow

```
Developer pushes code
    │
    ▼
GitHub Actions runs ci.yml
    ├── TFLint + Checkov check IaC
    ├── Docker build → Trivy scan (fail on CRITICAL/HIGH)
    ├── CycloneDX SBOM generation
    ├── Cosign sign image
    └── Push signed image → ACR
    │
    ▼ (for deploy.yml — manual)
Update GitOps repo with new image tag
    │
    ▼
FluxCD detects change (1-minute polling)
    └── Applies to AKS cluster
```

## Evidence

- `terraform/bootstrap/main.tf` — all bootstrap Azure resources + SP
- `terraform/modules/networking/main.tf` — all networking resources
- `terraform/modules/aks/main.tf` — AKS cluster + node pools
- `terraform/modules/keyvault/main.tf` — Key Vault with private endpoint
- `terraform/modules/identity/main.tf` — Workload Identity + federated credentials
- `terraform/modules/monitoring/main.tf` — Prometheus, Grafana, Log Analytics Helm releases
- `terraform/modules/security/main.tf` — Gatekeeper Helm, Azure Policy, ConstraintTemplates
- `terraform/modules/backup/main.tf` — Velero Helm, Blob Storage, Schedule CRD
- `terraform/modules/gitops/main.tf` — FluxCD Helm + GitRepository + Kustomization
- `terraform/environments/prod/main.tf` — full module wiring for production
- `.github/workflows/ci.yml`, `terraform.yml`, `deploy.yml`, `drift.yml` — all CI/CD workflows
- `gitops/clusters/production/helm/` — 4 HelmRepository + 4 HelmRelease manifests
- `scripts/install-tools.sh` — tool installation conventions
