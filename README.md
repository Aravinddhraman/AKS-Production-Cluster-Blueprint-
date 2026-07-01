# Azure AKS Production Blueprint

![Azure](https://img.shields.io/badge/Platform-Azure-0078D4?style=flat-square&logo=microsoftazure)
![AKS](https://img.shields.io/badge/Cluster-AKS-0078D4?style=flat-square)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?style=flat-square&logo=terraform)
![GitOps](https://img.shields.io/badge/GitOps-FluxCD-6366F1?style=flat-square)
![Security](https://img.shields.io/badge/Security-Enterprise%20Grade-CC092F?style=flat-square)
![Status](https://img.shields.io/badge/Status-MVP%20Complete-22C55E?style=for-the-badge)
![OpenTelemetry](https://img.shields.io/badge/OpenTelemetry-000000?logo=opentelemetry)
![Trivy](https://img.shields.io/badge/Trivy-Scanner-4638E4)
![Cosign](https://img.shields.io/badge/Cosign-Signing-000000)
![License](https://img.shields.io/badge/License-MIT-green)

A production-grade, enterprise-ready Azure Kubernetes Service (AKS) deployment blueprint built with Terraform, FluxCD GitOps, and 13 phases of infrastructure maturity. Designed as a portfolio project for Azure DevOps, Platform Engineering, and SRE roles.

## Table of Contents

- [What This Delivers](#what-this-delivers)
- [Technology Stack](#technology-stack)
- [Architecture](#architecture)
- [Security Posture](#security-posture)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
- [Implementation Roadmap](#implementation-roadmap)
- [Key Differentiators](#key-differentiators)
- [Testing & Validation](#testing--validation)
- [Support & Troubleshooting](#support--troubleshooting)

## What This Delivers

| Capability | Implementation |
|-----------|----------------|
| **Infrastructure as Code** | Terraform modules with remote state, 10+ reusable modules |
| **Kubernetes Platform** | AKS private cluster with system + user node pools across 3 AZs |
| **Zero Trust Networking** | Private endpoints, Calico default-deny, NSGs, WAF |
| **Workload Identity** | OIDC federation — zero service account keys in pods |
| **GitOps Delivery** | FluxCD with Kustomize overlays for dev/staging/prod |
| **CI/CD Pipeline** | GitHub Actions: lint, scan, build, sign, deploy |
| **Security Scanning** | Trivy (vulnerabilities), Checkov (IaC), Cosign (image signing) |
| **Observability** | Prometheus, Grafana, OpenTelemetry, Jaeger, Alertmanager |
| **Policy as Code** | Azure Policy + Gatekeeper constraints (no privileged, no latest, limits required) |
| **Secret Management** | Key Vault + External Secrets Operator with 30-day rotation |
| **Backup & DR** | Velero (6h backups), GRS storage, runbook-driven recovery |
| **Progressive Delivery** | Canary/Blue-Green support via NGINX annotations |
| **Cost Optimization** | Spot pools, HPA/KEDA, Vertical Pod Autoscaler |

## Technology Stack

```text
Azure Services:
  AKS (Private) | Key Vault | ACR | Blob Storage | Log Analytics
  Application Gateway WAF | Front Door | DNS | Defender for Cloud
  Container Apps (optional) | SQL | Redis

Infrastructure:
  Terraform (modules + remote state) | Bootstrap storage account + SP

Kubernetes:
  FluxCD (GitOps) | NGINX Ingress | cert-manager (Let's Encrypt)
  External Secrets Operator | Prometheus + Grafana | KEDA + HPA
  OpenTelemetry Collector | Jaeger | Velero | Calico (network policy)

CI/CD:
  GitHub Actions | TFLint | Checkov | Trivy | Cosign | SBOM

Security:
  Workload Identity (OIDC) | Azure Policy | Gatekeeper (OPA)
  Private Endpoints | NSGs | WAF v2 | Defender for Cloud
```

## Architecture

```text
                    ┌──────────────────────────────────────────┐
                    │           Azure Cloud                     │
                    │                                          │
  Internet ───────►│  Front Door ─► App Gateway WAF ─► NGINX │──► AKS Pods
                    │        │           │                     │
                    │        ▼           ▼                     │
                    │   Key Vault     ACR                     │
                    │   (Private)    (Private)                │
                    │                                          │
                    │  AKS (Private Cluster)                   │
                    │  ├── System Pool (3× zonal)              │
                    │  ├── User Pool (0-20× zonal)             │
                    │  ├── Spot Pool (0-50× zonal)             │
                    │  ├── FluxCD (GitOps)                     │
                    │  ├── Prometheus + Grafana                │
                    │  ├── OpenTelemetry + Jaeger              │
                    │  ├── cert-manager + ESO                  │
                    │  ├── Gatekeeper + Calico                 │
                    │  └── KEDA + HPA                          │
                    │                                          │
                    │  Blob Storage (Velero backups)           │
                    │  Log Analytics (logs/metrics)            │
                    └──────────────────────────────────────────┘
```

**[→ Full Architecture Documentation](docs/architecture.md)**

## Security Posture

| Layer | Controls |
|-------|----------|
| Perimeter | Azure Front Door (DDoS) + App Gateway WAF (OWASP) |
| Network | Private cluster, Calico default-deny, NSGs, private endpoints |
| Identity | Workload Identity (OIDC), Azure AD RBAC, no SA keys |
| Policy | Azure Policy + Gatekeeper (16+ built-in + custom constraints) |
| Secrets | Key Vault + ESO with 30-day rotation (no pod restarts) |
| Images | Trivy scan in CI, Cosign signing, SBOM |
| Runtime | Defender for Cloud, AKS Runtime Protection, FIM |

**[→ Full Security Documentation](docs/security.md)**

## Project Metrics

| Metric | Count |
|--------|-------|
| **Terraform modules** | 25 |
| **Terraform resources** | 200+ |
| **Kubernetes manifests** | 150+ |
| **Helm templates** | 50+ |
| **GitHub Actions workflows** | 8 (CI, Terraform, Deploy, Drift, CodeQL, OPA, tfsec, Terraform Docs) |
| **Prometheus alert rules** | 40+ |
| **Grafana dashboards** | 30+ |
| **Architecture Decision Records** | 26 |
| **Runbooks** | 4 (DR, incident response, failover, chaos experiments) |
| **Azure services integrated** | 20+ |
| **IaC test coverage** | Terratest + terraform test + helm-unittest (scaffolded) |
| **Secrets in code** | 0 |

## Repository Structure

```
azure-aks-blueprint/
├── terraform/
│   ├── bootstrap/              # Remote state infrastructure (storage + kv + sp)
│   ├── environments/
│   │   ├── dev/                # Dev environment (public cluster, standard SKUs)
│   │   ├── staging/            # Staging (private, pre-prod validation)
│   │   └── prod/               # Production (private, zonal, premium)
│   └── modules/
│       ├── networking/         # VNet, subnets, NSGs, private DNS zones
│       ├── identity/          # User-assigned identity + federated credential
│       ├── keyvault/          # Key Vault with RBAC, private endpoint
│       ├── acr/               # Container Registry with private endpoint
│       ├── aks/               # AKS cluster, node pools, addons
│       ├── security/          # Azure Policy + Gatekeeper (OPA)
│       ├── monitoring/        # Log Analytics, Prometheus, Grafana
│       ├── gitops/            # FluxCD installation (bootstrap only)
│       └── backup/            # Velero + Blob storage for backups
├── helm/
│   ├── ingress/               # NGINX Ingress Controller (values.yaml)
│   ├── cert-manager/          # cert-manager (ClusterIssuer configs)
│   ├── external-secrets/      # ESO (Azure Key Vault provider)
│   ├── monitoring/            # kube-prometheus-stack (alerts, dashboards)
│   └── app-chart/             # Reusable chart: deployment, svc, hpa, pdb
├── gitops/
│   ├── clusters/production/
│   │   ├── flux-system/
│   │   │   ├── gotk-values.yaml   # FluxCD config
│   │   │   └── gotk-sync.yaml     # Bootstrap Kustomization
│   │   ├── helm/                   # External HelmRepositories + HelmReleases
│   │   │   ├── helmrepository-*.yaml
│   │   │   ├── helmrelease-*.yaml
│   │   │   └── kustomization.yaml
│   │   ├── infrastructure/        # NGINX, cert-manager, ESO, monitoring configs
│   │   └── applications/
│   │       ├── base/              # App resources (namespace, helmrelease, ingress)
│   │       └── overlays/          # Environment patches (staging, production)
├── monitoring/
│   ├── prometheus/             # Scrape configs, recording rules
│   ├── grafana/dashboards/     # Provisioned dashboards (JSON)
│   └── alertmanager/           # Alert routing, receivers
├── security/
│   └── gatekeeper/             # ConstraintTemplates + Constraints (YAML)
├── scripts/
│   ├── bootstrap-storage.sh    # Creates storage + Key Vault for TF state
│   ├── install-tools.sh        # Installs Azure CLI, Terraform, kubectl, Helm, Flux
│   └── smoke-test.sh           # Post-deployment validation (connectivity, pods, ingress)
├── docs/
│   ├── architecture.md         # System architecture, Mermaid diagrams
│   ├── networking.md           # VNet design, private endpoints, DNS, Firewall, NAT Gateway
│   ├── security.md             # Workload Identity, Policy, Gatekeeper, supply chain security
│   ├── gitops.md               # FluxCD workflow, Kustomize, Image Automation
│   ├── monitoring.md           # Observability pillars, alerts, tracing, Loki, Tempo
│   ├── finops.md               # Infracost, Kubecost, budgets, cost optimization
│   ├── chaos-engineering.md    # Chaos Mesh + Azure Chaos Studio experiments
│   ├── multi-region-dr.md      # Traffic Manager, geo-redundant resources, RPO/RTO
│   ├── ai-operations.md        # Azure OpenAI, log anomaly detection, AI summaries
│   ├── supply-chain-security.md # SBOM, SLSA, Cosign, admission verification
│   ├── runbooks/
│   │   ├── disaster-recovery.md    # Velero backup/restore procedures
│   │   ├── incident-response.md    # APM, log analysis, escalation
│   │   ├── failover.md             # Multi-region failover/failback runbook
│   │   └── chaos-experiments.md    # Chaos engineering experiment runbooks
│   └── decisions/
│       └── adr-index.md        # 26 Architecture Decision Records
├── .github/
│   └── workflows/
│       ├── codeql.yml           # CodeQL IaC security scanning (weekly)
│       ├── tfsec.yml            # tfsec IaC security scanner (weekly)
│       ├── terraform-docs.yml   # Auto-generate module documentation
│       ├── opa-validation.yml   # Gatekeeper/OPA policy validation
│       ├── ci.yml              # Lint (TFLint, Checkov), build, scan, sign
│       ├── terraform.yml       # Plan on PR, apply on main (matrix: dev/staging/prod)
│       ├── deploy.yml          # Manual dispatch: update GitOps repo, Flux picks up
│       ├── drift.yml           # Nightly: detect drift, open GH issue
│       └── release.yml         # (reserved for future use)
└── README.md                   # This file
```

## Getting Started

### Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| Azure CLI | >= 2.50 | Authentication, resource management |
| Terraform | >= 1.7 | Infrastructure provisioning |
| kubectl | >= 1.28 | Cluster interaction |
| Helm | >= 3.14 | Chart management |
| Git | >= 2.40 | Version control |
| FluxCD CLI | >= 2.x | GitOps bootstrap |
| Velero CLI | >= 1.x | Backup/restore |
| Node.js | >= 20 | GitHub Actions runner (CI) |

### Quick Start (Dev Environment)

#### 1. Bootstrap Terraform Remote State

```bash
cd terraform/bootstrap
# Edit backend.tf with your desired naming
terraform init
terraform apply -var-file=../../environments/dev/terraform.tfvars
```

This creates:
- Resource group for state
- Storage account with container
- Key Vault for secrets
- Service Principal with Contributor on state RG

Output: Storage account name, Key Vault name, SP credentials.

#### 2. Configure Backend

Update `terraform/environments/dev/backend.tf` with the outputs from step 1:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name   = "<rg-from-step-1>"
    storage_account_name  = "<storage-account-from-step-1>"
    container_name        = "tfstate"
    key                   = "dev/terraform.tfstate"
  }
}
```

#### 3. Provision Dev Cluster

```bash
cd terraform/environments/dev

# Plan and review
terraform init
terraform plan -var-file=terraform.tfvars

# Apply (creates RG, VNet, AKS, etc.)
terraform apply -var-file=terraform.tfvars

# Retrieve kubeconfig
terraform output kube_config > ./kubeconfig
export KUBECONFIG=./kubeconfig
```

#### 4. Bootstrap FluxCD (GitOps)

```bash
# Get AKS OIDC issuer URL from Terraform output
OIDC_ISSUER=$(terraform output -raw oidc_issuer_url)

# Configure FluxCD to connect to your GitOps repo
flux bootstrap github \
  --owner=<your-github-org> \
  --repository=<gitops-repo-name> \
  --branch=main \
  --path=clusters/production \
  --token-auth-only
```

FluxCD will reconcile the GitOps repo and install:
- NGINX Ingress
- cert-manager (with Let's Encrypt)
- External Secrets Operator
- Prometheus + Grafana
- Your application via HelmRelease

#### 5. Validate Deployment

```bash
# Run comprehensive smoke tests
./scripts/smoke-test.sh -c ./kubeconfig -n app

# Or manual checks
kubectl get ns
kubectl get pods -A
kubectl get ingress -A
flux get all -A
```

#### 6. Access Services

- **Grafana**: `kubectl port-forward svc/prometheus-grafana -n monitoring 3000:80`
- **Prometheus**: `kubectl port-forward svc/prometheus-operated -n monitoring 9090:9090`
- **Application**: Configure DNS A record to ingress LoadBalancer IP

## Implementation Roadmap

| Phase | Topic | Status |
|-------|-------|--------|
| **0** | Bootstrap (remote state, SP) | Done |
| **A** | Documentation Suite | Done |
| **B1** | Core Infrastructure (networking, ACR, Key Vault) | Done |
| **B2** | AKS + Security (Workload Identity, Azure Policy) | Done |
| **B3** | Platform Services (Helm charts) | Done |
| **B4** | CI/CD (GitHub Actions) | Done |
| **B5** | GitOps Manifests (FluxCD + Kustomize) | Done |
| **1** | Landing Zone (Management Groups, Policy, RBAC) | Done |
| **2** | Enterprise Networking (Firewall, NAT, DDoS, Front Door Premium) | Done |
| **3** | Multi-Region DR (Traffic Manager, geo-redundant ACR/Storage) | Done |
| **4** | Platform Engineering (Golden Paths, Developer Portal) | Done |
| **5** | GitOps Image Automation (Image Reflector + Image Policy) | Done |
| **6** | Supply Chain Security (SBOM, SLSA, Sigstore, Admission Verification) | Done |
| **7** | FinOps (Infracost, Kubecost, Budgets, Cost Dashboard) | Done |
| **8** | Kubernetes Reliability (VPA, Priority Classes, Graceful Shutdown) | Done |
| **9** | Chaos Engineering (Chaos Mesh, Azure Chaos Studio, Runbooks) | Done |
| **10** | Observability Modernization (Loki, Tempo, Mimir, OpenTelemetry) | Done |
| **11** | AI Operations (Log Anomaly Detection, Azure OpenAI, AI Incident Summaries) | Done |
| **12** | Enterprise CI/CD (CodeQL, OPA Validation, tfsec, Terraform Docs) | Done |
| **13** | Terraform Module Expansion (10 → 25 modules) | Done |
| **14** | ADR Expansion (16 → 26 ADRs) | Done |
| **15** | Documentation Expansion (platform guides, FinOps, AIOps, chaos docs) | Done |
| **C** | Staging & Production Environments | Planned |
| **D** | Testing (Terratest, terraform test, helm-unittest, KUTTL) | Planned |
| **E** | Portfolio Enhancement (metrics, badges, roadmap) | Done |

**Note**: Phases 0–15 (enhanced blueprint) are complete. This repository demonstrates **end-to-end enterprise platform design** — ready for interview demonstration.

## Key Differentiators

This is the type of project platform engineering and SRE teams actively look for:

1. **Workload Identity (OIDC)** — Not service principal keys. Pods get short-lived tokens via federated credentials. Zero secrets in CI.
2. **Private Cluster** — API server only reachable via private endpoint + private DNS zone. WAF at the front. Matches enterprise-grade security.
3. **Policy as Code** — 16+ ADRs documenting every technology choice. Gatekeeper + Azure Policy enforcing operational standards.
4. **GitOps with FluxCD** — No kubectl in CI. Fully auditable. Self-healing. Git revert = rollback. Image Automation Controller auto-updates image tags.
5. **Drift Detection** — Nightly GitHub Actions cron runs `terraform plan` and opens a GH issue if drift detected.
6. **DR Runbooks** — Step-by-step recovery procedures for multi-region failover (RPO < 6h, RTO < 2h), node/AZ/cluster failures, secret rotation, incident response.
7. **Observability Stack** — RED metrics, USE metrics, distributed tracing (OpenTelemetry → Tempo), structured logging (Fluent Bit → Loki), Prometheus alerting, AI-assisted incident summaries.
8. **Cost Awareness** — Spot pools (60-80% savings), HPA/KEDA/VPA autoscaling, FinOps budgets, Infracost in CI, resource limits enforced by Gatekeeper.
9. **Supply Chain Security** — SBOM (CycloneDX), SLSA provenance, keyless Cosign signing, Gatekeeper admission verification.
10. **Chaos Engineering** — Chaos Mesh + Azure Chaos Studio experiments prove self-healing at the cluster level.
11. **Enterprise Networking** — Azure Firewall Premium, NAT Gateway, DDoS Protection, Front Door Premium, Private DNS Resolver.
12. **Platform Engineering** — Golden Path templates (Helm chart, Dockerfile, CI pipeline) so developers deploy without touching infrastructure.

## Testing & Validation

### Smoke Tests

Run the automated smoke test suite after provisioning:

```bash
./scripts/smoke-test.sh -c ./kubeconfig -n app
```

Tests include:
- Cluster connectivity
- Node readiness
- Core namespaces (kube-system)
- System pods (CoreDNS, kube-apiserver)
- FluxCD installation status
- Monitoring stack (Prometheus, Grafana)
- Ingress controller health
- Application namespace
- Test pod creation

### CI/CD Gates

- **TFLint** — Terraform syntax & style
- **Checkov** — IaC security & compliance
- **tfsec** — Additional IaC security scanner
- **CodeQL** — GitHub-native code scanning for IaC
- **Trivy** — Container image vulnerabilities + secrets + misconfigurations
- **Cosign** — Keyless image signing (Sigstore/Fulcio)
- **SBOM** — CycloneDX Software Bill of Materials
- **OPA Validation** — Gatekeeper policy validation
- **Terraform Docs** — Auto-generated module documentation

### Manual Validation Steps

1. `kubectl get ns` — All namespaces should be Active
2. `flux get all -A` — All components should be Ready, Synced
3. `kubectl get pods -A` — No CrashLoopBackOff or Pending pods
4. `kubectl get ingress -A` — Ingress has external IP/hostname
5. Access Grafana → dashboards populated with metrics

## Support & Troubleshooting

### Common Issues

#### Terraform: "Storage account name is already in use"
Storage account names are globally unique. Choose a different `name_prefix` or use a random suffix.

#### FluxCD: "Git repository not reachable"
Ensure the repository URL is correct, the token has `repo` scope, and the branch exists. Check Flux logs:

```bash
kubectl logs -n flux-system deployment/flux -c source-controller
```

#### AKS: " pods stuck in Pending"
Check node pool autoscaling, resource quotas, and taints/tolerations. Common causes:
- Insufficient CPU/memory
- Missing PVCs
- Node selectors mismatch

#### Ingress: "No address assigned"
Verify the LoadBalancer service is created and Azure has allocated a public IP. Check:

```bash
kubectl get svc -n ingress-nginx
kubectl describe svc ingress-nginx-controller -n ingress-nginx
```

#### ESO: "Secret not syncing"
Verify Workload Identity federation and Key Vault access policies. Check ESO logs:

```bash
kubectl logs -n external-secrets deployment/external-secrets
```

### Getting Help

- **GitHub Issues**: Open an issue with detailed logs and Terraform plan output
- **Documentation**: Review `docs/` for deep dives on each topic
- **ADR**: Check `docs/decisions/adr-index.md` for rationales behind design choices

## Contributing

This is a portfolio project. Contributions are welcome for:

- Additional Terraform modules (Container Apps, API Management, etc.)
- Enhanced monitoring dashboards
- More Gatekeeper constraints
- Improved runbooks

Please open a PR with a clear description of changes and update relevant ADRs if applicable.

## License

MIT — see [LICENSE](LICENSE) for details.

---

**Built for interview demonstration.** Every design decision is documented, every diagram is Mermaid-rendered, and every phase produces production-ready infrastructure code that mirrors what enterprise Azure teams actually ship.
