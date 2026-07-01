# Architecture

## Overview

This repository provisions a **production-grade AKS cluster** on Microsoft Azure following enterprise landing zone principles. Every component is designed for high availability, security, and operational maturity.

## Design Principles

| Principle | Implementation |
|-----------|---------------|
| **Infrastructure as Code** | Terraform modules with remote state in Azure Storage |
| **GitOps** | FluxCD watches a dedicated GitOps repo; no kubectl from CI |
| **Zero Trust** | Private cluster, Workload Identity, network policies, Azure Policy |
| **Observability** | Prometheus, Grafana, OpenTelemetry, Jaeger distributed tracing |
| **Policy as Code** | Gatekeeper constraints + Azure Policy enforce standards |
| **Progressive Delivery** | Canary/Blue-Green via Argo Rollouts or NGINX canary ingress |
| **Cost Awareness** | Spot pools, HPA/KEDA autoscaling, resource limits enforced |

## System Architecture

```mermaid
graph TB
    subgraph "Azure Cloud"
        subgraph "Network Layer"
            AGW[Azure Application Gateway<br/>WAF v2]
            FD[Azure Front Door<br/>Global Routing]
            DNS[Azure DNS / ExternalDNS]
            VNET[Virtual Network<br/>10.0.0.0/8]
        end

        subgraph "AKS Cluster (Private)"
            API[API Server<br/>Private Endpoint]
            ING[NGINX Ingress<br/>Internal + External]
            ESO[External Secrets<br/>Operator]
            CM[cert-manager<br/>Let's Encrypt]
            FLUX[FluxCD<br/>GitOps]
            PROM[Prometheus]
            GRAF[Grafana]
            JAEG[Jaeger / Tempo]
            OTLP[OpenTelemetry<br/>Collector]
            GK[Gatekeeper<br/>OPA]
            NS[Network Policy<br/>Calico]
            KEDA[KEDA]
            HPA[HPA]
        end

        subgraph "Supporting Services"
            ACR[Azure Container<br/>Registry]
            KV[Key Vault<br/>Private Endpoint]
            LA[Log Analytics<br/>Workspace]
            STOR[Storage Account<br/>Terraform State]
            DBS[(Azure SQL /<br/>Redis Cache)]
        end
    end

    FD --> AGW
    AGW --> ING
    DNS --> ING
    VNET --> API
    VNET --> AGW
    VNET --> KV
    VNET --> ACR

    ING --> NS
    FLUX --> ACR
    FLUX --> ING
    ESO --> KV
    CM --> ING
    PROM --> GRAF
    OTLP --> JAEG
    OTLP --> PROM
    GK --> NS

    style API fill:#e1f5fe
    style AGW fill:#fff3e0
    style KV fill:#fce4ec
    style ACR fill:#f3e5f5
    style FLUX fill:#e8f5e8
```

## Network Topology

```
Azure Virtual Network: 10.0.0.0/8
├── System Subnet:        10.0.0.0/16   (AKS system node pool, private endpoints)
├── Workload Subnet:      10.1.0.0/16   (AKS user node pool, pods)
├── Ingress Subnet:       10.2.0.0/16   (NGINX + Application Gateway)
├── Private Endpoints:    10.3.0.0/16   (Key Vault, ACR, Storage, SQL)
└── Jumpbox Subnet:       10.4.0.0/24   (Bastion, admin access)

Network Policies: Calico (enforced on workload subnet)
DNS: Private Azure DNS zones (privatelink.*) + ExternalDNS for public records
```

### Traffic Flow

```mermaid
sequenceDiagram
    participant User
    participant FD as Azure Front Door
    participant AGW as App Gateway (WAF)
    participant NGINX as NGINX Ingress
    participant SVC as Kubernetes Service
    participant POD as Application Pod

    User->>FD: HTTPS Request
    FD->>AGW: Route to region
    Note over AGW: WAF: OWASP rules,<br/>rate limiting, bot protection
    AGW->>NGINX: Forward (HTTPS)
    Note over NGINX: TLS termination,<br/>cert-manager auto-renewal
    NGINX->>SVC: HTTP (internal)
    SVC->>POD: Load balance
    POD-->>SVC: Response
    SVC-->>NGINX: HTTP
    NGINX-->>AGW: HTTPS
    AGW-->>FD: Response
    FD-->>User: HTTPS
```

## Security Model

```mermaid
graph LR
    subgraph "Identity"
        MI[Managed Identity]
        WI[Workload Identity<br/>OIDC Federation]
        RBAC[Azure RBAC<br/>+ K8s RBAC]
    end

    subgraph "Policy Enforcement"
        AP[Azure Policy<br/>Built-in + Custom]
        GK[Gatekeeper<br/>Constraints]
        NSG[Network Security<br/>Groups]
        NP[Network Policy<br/>Calico]
    end

    subgraph "Secrets"
        KV[Key Vault]
        ESO[External Secrets<br/>Operator]
        SEC[K8s Secrets<br/>auto-rotated]
    end

    subgraph "Image Security"
        SCAN[Trivy Scan<br/>in CI]
        COSIGN[Cosign<br/>Image Signing]
        ACR_POL[ACR Trusted<br/>Policies]
    end

    WI --> RBAC
    MI --> RBAC
    AP --> GK
    GK --> NP
    KV --> ESO --> SEC
    SCAN --> COSIGN --> ACR_POL

    style WI fill:#e1f5fe
    style KV fill:#fce4ec
    style GK fill:#fff3e0
    style SCAN fill:#e8f5e8
```

### Security Layers

| Layer | Controls |
|-------|----------|
| **Network** | Private cluster, NSGs, Calico network policies, private endpoints |
| **Identity** | Workload Identity (no service account keys), Azure AD RBAC |
| **Policy** | Azure Policy (no privileged containers, no latest tags, resource limits), Gatekeeper |
| **Secrets** | Key Vault + External Secrets Operator with 30-day rotation |
| **Images** | Trivy scan in CI, Cosign signing, ACR trusted registry |
| **Runtime** | Defender for Cloud, AKS Runtime Protection, FIM |

## Terraform Module Architecture

```
terraform/
├── bootstrap/
│   └── main.tf              # Storage account + SP for remote state (run once)
├── environments/
│   ├── dev/
│   │   ├── main.tf          # Calls modules with dev-specific values
│   │   ├── variables.tf
│   │   ├── terraform.tfvars
│   │   └── backend.tf        # Dev state backend config
│   ├── staging/
│   └── prod/
└── modules/
    ├── networking/
    │   ├── main.tf           # VNet, subnets, NSGs, route tables
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── private-dns.tf    # Private DNS zones for privatelink
    ├── identity/
    │   ├── main.tf           # User-assigned MI, federated credentials
    │   └── outputs.tf
    ├── keyvault/
    │   ├── main.tf           # Key Vault, access policies
    │   ├── variables.tf
    │   └── outputs.tf
    ├── acr/
    │   ├── main.tf           # ACR with SKU, admin toggle, private endpoint
    │   └── outputs.tf
    ├── aks/
    │   ├── main.tf           # AKS cluster, node pools, addons
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── kubeconfig.tf      # Kubeconfig output (sensitive)
    ├── ingress/
    │   ├── main.tf           # NGINX + cert-manager Helm releases
    │   └── variables.tf
    ├── monitoring/
    │   ├── main.tf           # Log Analytics + Prometheus + Grafana
    │   └── variables.tf
    ├── security/
    │   ├── main.tf           # Azure Policy + Gatekeeper
    │   └── variables.tf
    ├── gitops/
    │   ├── main.tf           # FluxCD installation
    │   └── variables.tf
    └── backup/
        ├── main.tf           # Velero + Blob Storage backup target
        └── variables.tf
```

### Module Dependency Graph

```mermaid
graph TD
    BOOT[terraform/bootstrap]
    NET[modules/networking]
    ID[modules/identity]
    KV[modules/keyvault]
    ACR[modules/acr]
    AKS[modules/aks]
    ING[modules/ingress]
    MON[modules/monitoring]
    SEC[modules/security]
    GITOPS[modules/gitops]
    BP[modules/backup]

    BOOT --> NET
    NET --> ID
    NET --> KV
    NET --> ACR
    ID --> AKS
    KV --> AKS
    ACR --> AKS
    AKS --> ING
    AKS --> MON
    AKS --> SEC
    AKS --> GITOPS
    AKS --> BP

    style BOOT fill:#fff3e0
    style AKS fill:#e1f5fe
    style GITOPS fill:#e8f5e8
```

## GitOps Workflow

```mermaid
graph LR
    DEV[Developer]
    GHA[GitHub Actions]
    ACR[Azure Container Registry]
    GREPO[GitOps Repository]
    FLUX[FluxCD in AKS]
    K8S[AKS Cluster]

    DEV -->|1. Push code| GHA
    GHA -->|2. Build + Scan| GHA
    GHA -->|3. Push image| ACR
    GHA -->|4. Update kustomize/helm| GREPO
    FLUX -->|5. Detect change| GREPO
    FLUX -->|6. Apply to cluster| K8S

    style GHA fill:#fff3e0
    style FLUX fill:#e8f5e8
    style K8S fill:#e1f5fe
```

### GitOps Repository Structure

```
gitops/
├── clusters/
│   ├── production/
│   │   ├── flux-system/
│   │   │   └── gotk-sync.yaml
│   │   └── infrastructure.yaml   # Cluster infrastructure
│   └── staging/
│       └── flux-system/
├── infrastructure/
│   ├── nginx-ingress/
│   ├── cert-manager/
│   ├── external-secrets/
│   ├── monitoring/
│   └── security/
└── applications/
    ├── base/                     # Kustomize base manifests
    │   ├── deployment.yaml
    │   ├── service.yaml
    │   ├── hpa.yaml
    │   └── kustomization.yaml
    └── overlays/
        ├── production/
        │   ├── kustomization.yaml
        │   └── patches/
        └── staging/
```

## CI/CD Pipeline

```mermaid
graph LR
    PUSH[Developer Push]
    LINT[Terraform<br/>Validate + TFLint]
    SCAN[Trivy + Checkov]
    PLAN[Terraform Plan]
    BUILD[Docker Build]
    TRI[Trivy Image Scan]
    SBOM[SBOM Generation]
    COSIGN[Cosign Signing]
    PUSH_ACR[Push to ACR]
    UPDATE[Update GitOps Repo]
    DEPLOY[FluxCD Deploys]
    SMOKE[Smoke Tests]
    APPROVE{Manual Approval}
    PROD[Production Canary]

    PUSH --> LINT
    LINT --> SCAN
    SCAN --> PLAN
    PLAN --> BUILD
    BUILD --> TRI
    TRI --> SBOM
    SBOM --> COSIGN
    COSIGN --> PUSH_ACR
    PUSH_ACR --> UPDATE
    UPDATE --> DEPLOY
    DEPLOY --> SMOKE
    SMOKE --> APPROVE
    APPROVE -->|Yes| PROD

    style SCAN fill:#fce4ec
    style COSIGN fill:#e8f5e8
    style APPROVE fill:#fff3e0
```

## Disaster Recovery

```mermaid
graph TD
    FAIL[Failure Detected]
    CHECK{Assess Failure}
    NEW[Create New AKS Cluster<br/>via Terraform]
    VELERO[Velero Restore<br/>from Azure Blob]
    DNS[Restore DNS Records<br/>ExternalDNS]
    VALID[Validate Services<br/>Smoke tests]
    TRAFFIC[Traffic Live via<br/>Front Door routing]

    FAIL --> CHECK
    CHECK -->|Cluster lost| NEW
    NEW --> VELERO
    VELERO --> DNS
    DNS --> VALID
    VALID --> TRAFFIC

    style FAIL fill:#fce4ec
    style TRAFFIC fill:#e8f5e8
```

### RPO/RTO Targets

| Scenario | RPO | RTO |
|----------|-----|-----|
| Node pool failure | 0 (multi-zone) | < 5 min |
| AZ-level outage | 0 (multi-AZ) | < 5 min |
| Cluster failure | < 1 hour (Velero backups every 6h) | < 2 hours |
| Regional outage | < 1 hour | < 4 hours (cross-region) |

## Monitoring & Observability Stack

```mermaid
graph TB
    subgraph "Data Collection"
        APP[Application<br/>OpenTelemetry SDK]
        K8S[Kubernetes<br/>Node Exporter]
        KSM[Kube State<br/>Metrics]
        CAD[cAdvisor<br/>Container Metrics]
        NGX[NGINX<br/>Metrics]
    end

    subgraph "Collection & Processing"
        OTLP[OpenTelemetry<br/>Collector]
        FB[Fluent Bit<br/>Log Collection]
    end

    subgraph "Storage"
        PROM[Prometheus<br/>Metrics]
        LOKI[Loki<br/>Logs]
        LA[Log Analytics]
    end

    subgraph "Visualization"
        GRAF[Grafana]
        TEMPO[Tempo<br/>Traces]
        JAEG[Jaeger]
    end

    APP --> OTLP
    K8S --> PROM
    KSM --> PROM
    CAD --> PROM
    NGX --> PROM
    APP --> JAEG
    OTLP --> PROM
    OTLP --> TEMPO
    OTLP --> JAEG
    FB --> LOKI
    FB --> LA

    PROM --> GRAF
    LOKI --> GRAF
    TEMPO --> GRAF

    style PROM fill:#e1f5fe
    style GRAF fill:#fff3e0
    style OTLP fill:#e8f5e8
```

## Component Interaction Map

```mermaid
graph TB
    subgraph "CI/CD (GitHub Actions)"
        CI_LINT[TFLint + Checkov]
        CI_BUILD[Docker Build]
        CI_TRIVY[Trivy Scan]
        CI_COSIGN[Cosign Sign]
    end

    subgraph "GitOps (FluxCD)"
        FLUX_SOURCE[Source Controller]
        FLUX_KUSTOM[Kustomize Controller]
        FLUX_HELM[Helm Controller]
        FLUX_NOTIFY[Notification Controller]
    end

    subgraph "AKS Cluster"
        INGRESS[NGINX Ingress]
        ESO_SEC[External Secrets]
        CERT_MGR[cert-manager]
        PROM_MGR[Prometheus Operator]
        GK_MGR[Gatekeeper]
        KEDA_MGR[KEDA]
        VELERO_MGR[Velero]
    end

    subgraph "Azure Services"
        ACR_SVC[ACR]
        KV_SVC[Key Vault]
        STOR_SVC[Storage Account]
    end

    CI_LINT --> CI_BUILD --> CI_TRIVY --> CI_COSIGN --> ACR_SVC
    FLUX_SOURCE --> FLUX_KUSTOM --> FLUX_HELM
    FLUX_HELM --> INGRESS
    FLUX_HELM --> ESO_SEC
    FLUX_HELM --> CERT_MGR
    FLUX_HELM --> PROM_MGR
    FLUX_HELM --> GK_MGR
    FLUX_HELM --> KEDA_MGR
    FLUX_HELM --> VELERO_MGR

    ESO_SEC --> KV_SVC
    VELERO_MGR --> STOR_SVC
    INGRESS --> ACR_SVC

    style ACR_SVC fill:#f3e5f5
    style KV_SVC fill:#fce4ec
    style FLUX_KUSTOM fill:#e8f5e8
```

## Evidence

- `Azure/terraform/modules/` — all module directories created for implementation
- `Azure/helm/` — Helm chart directories scaffolded
- `Azure/gitops/` — GitOps repository structure scaffolded
- `Azure/monitoring/` — Monitoring stack directories scaffolded
- `Azure/security/` — Security policy directories scaffolded
- All diagrams based on the Phase 1–13 blueprint specified by the user
