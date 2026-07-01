# Architecture

## Layered Infrastructure Architecture

The project follows a **layered Terraform module architecture** where each environment (dev/staging/prod) composes the same reusable modules. Modules depend on each other through explicit output-to-input wiring.

```
terraform/
├── bootstrap/                          # Layer 0: State infrastructure (once)
│   └── Creates: RG, Storage Account, Key Vault, Service Principal
│
├── environments/
│   ├── dev/                            # Layer 1: Dev environment
│   │   └── Reduced configuration (public cluster, Standard SKUs, no spot)
│   ├── staging/                        # Layer 2: Staging environment
│   │   └── Private cluster, Premium SKUs
│   └── prod/                           # Layer 3: Production environment
│       └── Private cluster, zonal, Premium, all features enabled
│
└── modules/                            # Reusable modules (composed by environments)
    ├── networking/                     # Foundation layer — created first
    ├── identity/                       # Depends on: networking (via AKS OIDC)
    ├── keyvault/                       # Depends on: networking (private endpoint)
    ├── acr/                            # Depends on: networking (private endpoint)
    │
    ├── aks/                            # Core layer — depends on identity, keyvault, acr
    │   └── system + user + spot node pools
    │
    ├── security/                       # Depends on: aks, monitoring (Log Analytics)
    │   └── Azure Policy + Gatekeeper Helm + ConstraintTemplates
    │
    ├── monitoring/                     # Depends on: aks (kubeconfig)
    │   └── Log Analytics + Prometheus + Grafana
    │
    ├── gitops/                         # Depends on: aks (kubeconfig)
    │   └── FluxCD Helm release + GitRepository + Kustomization
    │
    └── backup/                         # Depends on: aks (kubeconfig)
        └── Velero Helm release + Schedule CRD
```

### Module Dependency Flow (verified from `main.tf` files)

```
bootstrap
  └── networking                      ← VNet, subnets, NSGs, private DNS zones
      ├── identity                    ← Managed Identity + federated credential
      ├── keyvault                    ← Key Vault with private endpoint
      ├── acr                         ← Container Registry with private endpoint
  │
  identity ───► aks                   ← System + user + spot node pools
  keyvault ───► aks
  acr      ───► aks
  │
  aks ──► security                    ← Azure Policy + Gatekeeper (depends_on: [aks])
  aks ──► monitoring                  ← Prometheus + Grafana (depends_on: [aks])
  aks ──► gitops                      ← FluxCD bootstrap (depends_on: [aks])
  aks ──► backup                      ← Velero + Blob Storage (depends_on: [aks])
```

## Network Architecture

Verified from `terraform/modules/networking/main.tf`:

```
Virtual Network: dynamically set per environment
├── System Subnet:        10.0.0.0/16    (AKS system node pool, private endpoints)
│   ├── NSG: Allow VNetInternal, Allow KubernetesApi (443, 9000), Allow HTTPS from Ingress, Deny All
│   └── Delegation: Microsoft.ContainerService/managedClusters
│
├── Workload Subnet:      10.1.0.0/16    (AKS user + spot node pools)
│   ├── NSG: Allow VNetInternal, Allow KubernetesApi, Allow from Ingress (ports 80/443/etc), Deny All
│   └── Delegation: Microsoft.ContainerService/managedClusters
│
├── Ingress Subnet:       10.2.0.0/16    (Application Gateway delegation)
│   ├── NSG: Allow HTTPS (443), Allow HTTP (80), Allow AppGW health probes (65200-65535), Deny All
│   └── Delegation: Microsoft.Network/applicationGateways
│
├── Private Endpoints:    10.3.0.0/16    (Key Vault, ACR, Storage, SQL)
│   └── private_endpoint_network_policies_enabled = true
│
└── Jumpbox Subnet:       10.4.0.0/24    (Bastion, admin access)
    ├── NSG: Allow SSH (22) and RDP (3389) from jumpbox_allowed_ips, Deny All
```

Private DNS zones linked to VNet:
- `privatelink.vaultcore.azure.net` — Key Vault
- `privatelink.azurecr.io` — ACR
- `privatelink.blob.core.windows.net` — Storage (Velero)
- `privatelink.database.windows.net` — Azure SQL

## AKS Cluster Architecture

Verified from `terraform/modules/aks/main.tf`:

```
AKS Cluster (private by default)
├── System Node Pool
│   ├── VM: Standard_D4s_v5 (prod) / Standard_DS3_v2 (dev)
│   ├── Count: 3-5 (auto-scaling, min 3, max 5-10)
│   ├── OS: Ubuntu, max_pods: 250
│   ├── Taint: CriticalAddonsOnly=true:NoSchedule
│   ├── Zone spanning: [1, 2, 3] (commented out in code — see Concerns)
│   └── Host encryption enabled
│
├── User Node Pool
│   ├── VM: Standard_D4s_v5 (prod) / Standard_DS4_v2 (dev)
│   ├── Count: 1-3 → auto-scaling (min 0-1, max 10-20)
│   ├── OS: Ubuntu, max_pods: 250
│   └── No taints
│
└── Spot Node Pool (prod only)
    ├── VM: Standard_D2s_v3
    ├── Count: 0 (auto-scaling, min 0, max 50)
    ├── Priority: Spot, Eviction: Delete
    ├── Spot max price: -1 (pay up to regular price)
    ├── Taint: kubernetes.azure.com/scalesetpriority=spot:NoSchedule
    └── Labels: agentpool=spot, scalesetpriority=spot
```

Network profile (in-cluster):
- Plugin: `azure` (Azure CNI)
- Policy: `calico`
- DNS IP: configurable (default 10.0.0.10 in prod, 10.240.0.0/16 in prod)
- Outbound: `userAssignedNATGateway`
- Load balancer SKU: `standard`

Identity plumbing:
- OIDC issuer: enabled
- Workload Identity: enabled
- System-assigned + User-assigned MI
- AAD RBAC with managed Azure RBAC

## GitOps / Delivery Architecture

Verified from `terraform/modules/gitops/main.tf`, `gitops/clusters/production/`:

```
Developer push
    │
    ▼
GitHub Actions (.github/workflows/ci.yml)
    ├── TFLint + Checkov (IaC linting)
    ├── Docker build + Trivy scan
    ├── SBOM generation + Cosign signing
    └── Push image to ACR
    │
    ▼
GitHub Actions (.github/workflows/deploy.yml — manual dispatch)
    └── Update image tag in GitOps repo
    │
    ▼
FluxCD (in AKS, watching GitOps repo)
    ├── Source Controller → detects Git change
    ├── Kustomize Controller → applies overlays
    └── Helm Controller → renders + installs charts
    │
    ▼
AKS Cluster state matches Git
    │
    ▼
Drift Detection (.github/workflows/drift.yml — nightly cron)
    └── terraform plan → if drift, open GitHub issue
```

FluxCD controllers (5):
1. **Source Controller** — watches Git repos, Helm repos, S3 buckets
2. **Kustomize Controller** — applies Kustomize overlays
3. **Helm Controller** — renders and deploys Helm charts
4. **Notification Controller** — sends alerts on sync status
5. **Image Reflector** — auto-updates image tags when new images land in ACR

## Security Architecture (Layered)

Verified from `terraform/modules/security/main.tf`, `docs/security.md`:

```
Layer 1: Perimeter
├── Azure Front Door (DDoS Standard)
├── Application Gateway WAF v2 (OWASP 3.2, rate limiting)
└── Azure DDoS Protection Standard

Layer 2: Network
├── Private AKS cluster (no public FQDN)
├── Azure CNI + Calico network policy
├── NSGs on all subnets (default deny)
├── Private endpoints for ACR, Key Vault, Storage, SQL
└── AKS API server accessible only via private endpoint

Layer 3: Identity
├── Workload Identity (OIDC federation — no SA keys)
├── Azure AD RBAC (cluster-level + Azure resource-level)
└── System-assigned + User-assigned Managed Identity

Layer 4: Policy as Code
├── Azure Policy (built-in: non-root, no latest, require limits)
└── Gatekeeper (OPA) — 3 ConstraintTemplates:
    ├── K8sRequiredLabels (app, version, team)
    ├── K8sNoLatest (block :latest tags)
    └── K8sReadOnlyRootFS (enforce read-only root filesystem)

Layer 5: Secrets
├── Azure Key Vault (RBAC, purge protection, private endpoint)
├── External Secrets Operator (sync KV → K8s Secret)
└── 30-day secret rotation (KV built-in, no pod restart)

Layer 6: Image Security
├── Trivy scan in CI (CRITICAL/HIGH fail build)
├── Cosign signing (supply chain verification)
├── SBOM generation (CycloneDX)
└── ACR trusted registry policies

Layer 7: Runtime
├── Microsoft Defender for Cloud (standard tier)
├── AKS Runtime Protection
└── File Integrity Monitoring
```

## Monitoring Architecture

Verified from `terraform/modules/monitoring/main.tf`:

```
Data Collection Layer
├── Node Exporter (host metrics — port 9100)
├── Kube State Metrics (port 8080)
├── cAdvisor (container metrics — port 8080)
├── NGINX Ingress metrics (port 9113)
└── Application metrics (custom, port 8080)

Collection & Processing
├── Azure Monitor Data Collection Rule (Container Insights)
├── Fluent Bit DaemonSet (log collection → Loki)
└── OpenTelemetry Collector (traces → Prometheus + Jaeger)

Storage
├── Prometheus (kube-prometheus-stack 55.5.0)
│   ├── 30-day retention, 50GB size limit
│   ├── 6 custom alert rules (HighPodCPU, NodeDiskPressure, etc.)
│   └── Alertmanager (10Gi storage, 1 replica)
└── Grafana
    ├── 3 provisioned dashboards (cluster-overview, nginx-ingress, node-exporter)
    ├── Prometheus datasource
    └── Dashboard sidecar for ConfigMap-based dashboards

Logging
├── Log Analytics Workspace (configurable retention: 30-90 days)
└── Fluent Bit → Loki (scaffolded, not yet fully configured)

Alert Routing
└── Alertmanager with PrometheusRule CRDs
    ├── Node alerts: HighCPU, HighMemory, NodeNotReady, DiskPressure
    ├── Pod alerts: CrashLooping, OOMKilled, Pending
    ├── Deployment alerts: ReplicasMismatch
    ├── Ingress alerts: HighIngress5xxRate
    └── Certificate alerts: CertificateExpiringSoon, CertificateNotReady
```

## GitOps Repository Structure

Verified from `gitops/clusters/production/`:

```
gitops/clusters/production/
├── flux-system/
│   ├── gotk-values.yaml              # FluxCD Helm values
│   └── gotk-sync.yaml                # GitRepository + Kustomization bootstrap
│
├── helm/
│   ├── kustomization.yaml
│   ├── helmrepository-cert-manager.yaml
│   ├── helmrepository-external-secrets.yaml
│   ├── helmrepository-ingress-nginx.yaml
│   ├── helmrepository-prometheus.yaml
│   ├── helmrelease-cert-manager.yaml
│   ├── helmrelease-external-secrets.yaml
│   ├── helmrelease-ingress-nginx.yaml
│   ├── helmrelease-prometheus.yaml
│   └── charts/app-chart/              # Full app chart with templates
│
├── infrastructure/
│   ├── kustomization.yaml
│   ├── cert-manager/
│   │   ├── issuers-staging.yaml       # Staging ClusterIssuer
│   │   └── issuers-production.yaml    # Production ClusterIssuer
│   ├── external-secrets/
│   │   ├── clustersecretstore.yaml    # Cluster-level KV store
│   │   ├── secretstore.yaml           # Namespace-level KV store
│   │   └── external-secret-gemini.yaml # Gemini API key sync
│   └── ingress-nginx/                 # Empty — values via HelmRelease
│
├── applications/
│   ├── kustomization.yaml
│   ├── base/
│   │   ├── namespace.yaml
│   │   ├── helmrelease-app.yaml
│   │   ├── configmap-app-values.yaml
│   │   ├── ingress.yaml
│   │   └── kustomization.yaml
│   └── overlays/
│       ├── production/
│       │   ├── kustomization.yaml
│       │   └── app-values-patch.yaml  # 3x scale, external secrets, higher resources
│       └── staging/
│           ├── kustomization.yaml
│           └── app-values-patch.yaml  # 1x scale, debug mode
│
└── secrets/                           # Sensitive Helm values
    ├── cert-manager-values.yaml
    ├── external-secrets-values.yaml
    └── prometheus-values.yaml
```

## Evidence

- `terraform/modules/aks/main.tf` — system, user, spot node pools
- `terraform/modules/networking/main.tf` — 5 subnets, 4 NSGs, 4 private DNS zones
- `terraform/modules/identity/main.tf` — Workload Identity + federated credential
- `terraform/modules/security/main.tf` — Azure Policy assignments + Gatekeeper Helm + ConstraintTemplates
- `terraform/modules/monitoring/main.tf` — Log Analytics + Prometheus + Grafana + custom alert rules
- `terraform/modules/gitops/main.tf` — FluxCD installation
- `terraform/modules/backup/main.tf` — Velero installation
- `terraform/bootstrap/main.tf` — Remote state infrastructure
- `terraform/environments/prod/main.tf` — Production wiring (all 6 modules composed)
- `terraform/environments/dev/main.tf` — Dev wiring (all modules composed)
- `terraform/environments/staging/main.tf` — Staging wiring (all modules composed)
- `gitops/clusters/production/` — FluxCD + Kustomize manifests
- `docs/architecture.md` — system diagrams and component interaction
- `docs/decisions/adr-index.md` — 16 ADRs documenting all architecture decisions
