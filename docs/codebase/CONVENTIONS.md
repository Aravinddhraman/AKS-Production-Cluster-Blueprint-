# Conventions

## Terraform Naming

| Element | Convention | Example |
|---------|-----------|---------|
| Module names | snake_case | `module "networking"`, `module "identity"` |
| Resource names | snake_case | `azurerm_virtual_network.main`, `azurerm_subnet.system` |
| Resource display names | kebab-case with prefix | `${var.name_prefix}-vnet`, `${var.name_prefix}-subnet-system` |
| Variable names | snake_case | `name_prefix`, `vnet_address_space`, `aks_network_plugin` |
| Output names | snake_case | `vnet_id`, `subnet_ids`, `oidc_issuer_url` |
| locals | snake_case | `vnet_name`, `vnet_cidr`, `common_tags` |
| Data sources | snake_case | `data.azurerm_resource_group.current` |
| Provider aliases | snake_case | `provider "azurerm"`, `provider "helm"` |

## HCL Structure

- Comment blocks use `# ─────────────────────────────────────────────────────────────────` separators
- Each resource section begins with a descriptive comment header
- `locals {}` used for computed values (names, CIDRs, tag merges)
- `tags` map consistently includes `environment`, `managed_by="terraform"`, `project="aks-production-blueprint"`
- `depends_on = [module.aks]` used on modules that require the AKS cluster to exist first (security, monitoring, gitops, backup)

## Variable Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| Required variables (no default) | Must be passed explicitly | `resource_group_name`, `name_prefix` |
| Optional variables | Have sensible defaults | `kubernetes_version = "1.30"` |
| Sensitive variables | Marked with `sensitive = true` | `grafana_admin_password`, `subscription_id` |
| Type declarations | always present | `type = string`, `type = map(object({...}))` |
| Descriptions | always present | `"AKS cluster name"` |
| List defaults | Explicit list | `default = ["1", "2", "3"]` |
| Boolean defaults | Explicit true/false | `default = true`, `default = false` |

## Output Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| Output name | snake_case | `vnet_id`, `cluster_name`, `oidc_issuer_url` |
| Output value | Direct resource reference | `value = azurerm_virtual_network.main.id` |
| Sensitive outputs | `sensitive = true` | `kube_config`, `primary_shared_key` |
| Output description | Always present | `"Virtual network ID"` |

## Terraform State & Backend

- Remote state: `azurerm` backend pointing to Storage Account + Container
- State key pattern: `aks-{environment}.tfstate`
- Backend config in `backend.tf` files per environment
- Bootstrap script (`scripts/bootstrap-storage.sh`) creates state infrastructure
- Storage: Standard_LRS for dev, GRS implied (bootstrap uses Standard_LRS though)

## gitops/ YAML Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| File names | kebab-case + type suffix | `helmrelease-ingress-nginx.yaml` |
| Manifests | Standard Kubernetes API objects | `GitRepository`, `Kustomization`, `HelmRelease` |
| FluxCD resources | `source.toolkit.fluxcd.io/v1` | `GitRepository`, `Kustomization` |
| Kustomize | `kustomize.config.k8s.io/v1beta1` | Standard Kustomization format |
| Namespace annotations | Flux metadata annotations | `kustomize.toolkit.fluxcd.io/...` |

## Helm Value Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| Security context | `podSecurityContext` + `containerSecurityContext` always set | `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, `capabilities.drop: [ALL]` |
| Resource requests/limits | Always specified in requests/limits pattern | `requests: { cpu: 100m, memory: 128Mi } / limits: { cpu: 500m, memory: 256Mi }` |
| Replica counts | Explicit per component | `replicaCount: 2` for ingress, `replicas: 1` for Prometheus |
| Storage | `volumeClaimTemplate` for Prometheus/Grafana | `requests: { storage: 50Gi }` |

## GitOps Kustomize Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| Base overlays | `../../base` relative path | In production/staging kustomizations |
| Name prefixes | `namePrefix: prod-` for production | Applied in kustomization.yaml |
| Namespace | Explicitly set per overlay | `namespace: production` |
| Patches | `patchesStrategicMerge` for env-specific overrides | replica-patch.yaml, resources-patch.yaml |
| Images | `images:` section for image tag replacement | `newTag: v1.2.3` |

## Security Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| TLS | `ssl-redirect: "true"`, `hsts` enabled in ingress | HSTS max-age: 31536000 |
| Network | Default-deny via Calico GlobalNetworkPolicy | Ingress only from Application Gateway subnet |
| Identity | Zero service account keys — Workload Identity only | OIDC issuer + federated credentials |
| Secrets | No secrets in Git — ESO syncs from Key Vault | 30-day rotation, no pod restarts |
| RBAC | Azure AD RBAC enabled at cluster level | `azure_rbac_enabled = true` |

## Environment Separation

| Environment | Cluster | SKU | Node Count | Additional |
|------------|---------|-----|-----------|------------|
| dev | Public | Standard | 1-5 | No spot, public ACR |
| staging | Private | Premium | 2-10 | All features |
| prod | Private, zonal | Premium | 3+ | Spot pool, full security |

## Script Conventions

| Element | Convention |
|---------|-----------|
| Shebang | `#!/usr/bin/env bash` |
| Error handling | `set -euo pipefail` |
| Colors | RED, GREEN, YELLOW, NC variables for colored output |
| Functions | Named with descriptive prefixes: `log_info`, `log_warn`, `log_error`, `pass`, `fail` |
| Argument parsing | `getopts` for flags |
| Usage | `usage()` function with `EOF` heredoc |
| Output | Pass/fail counts with summary at end |

## Documentation Conventions

| Element | Convention |
|---------|-----------|
| ADRs | Numbered (ADR-001 through ADR-016), status, date, context/decision/consequences |
| Diagrams | Mermaid (graph, sequenceDiagram) for architecture |
| Tables | Used extensively for: controls, mappings, configurations |
| Evidence trails | Every section ends with an `## Evidence` list referencing source files |

## Evidence

- `terraform/bootstrap/main.tf` — naming patterns (resource names use `"rg-terraform-state-${var.location}"`)
- `terraform/modules/networking/main.tf` — comment block separators, NSG naming
- `terraform/modules/aks/main.tf` — node pool naming, security context patterns
- `terraform/environments/prod/variables.tf` — 389 variables with types, descriptions, defaults
- `helm/ingress/values.yaml` — security context conventions, topology spread constraints
- `helm/monitoring/values.yaml` — resource request/limit conventions, PrometheusRule definitions
- `helm/external-secrets/values.yaml` — security context, Workload Identity annotations
- `gitops/clusters/production/applications/overlays/production/kustomization.yaml` — Kustomize overlay pattern
- `scripts/*.sh` — script conventions (set -euo pipefail, getopts, colored output)
- `docs/decisions/adr-index.md` — ADR numbering and structure convention
