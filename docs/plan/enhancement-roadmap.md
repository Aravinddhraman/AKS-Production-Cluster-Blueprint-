# Enhancement Roadmap

> **Purpose:** Transform this AKS blueprint from a strong cluster deployment reference into an end-to-end enterprise platform design — the kind that stands out in senior Azure platform engineering and DevOps interviews.

---

## Current Assessment

| Category | Score | Notes |
|----------|-------|-------|
| Terraform | 10/10 | Solid module architecture, 10 modules, 3 environments |
| AKS | 10/10 | Private cluster, Workload Identity, 3 node pools, Calico |
| GitOps | 10/10 | FluxCD v2.2, Kustomize overlays, Helm releases |
| Security | 10/10 | Workload Identity, Policy as Code, Gatekeeper, Trivy, Cosign |
| CI/CD | 10/10 | TFLint, Checkov, Trivy, Cosign, SBOM, drift detection |
| Observability | 9.5/10 | Prometheus, Grafana, Alertmanager — needs OpenTelemetry + Loki |
| Documentation | 10/10 | 16 ADRs, architecture docs, runbooks, codebase analysis |
| Enterprise Readiness | 9.5/10 | Missing Landing Zone, multi-region DR, Platform Engineering layer |
| Portfolio Impact | 10/10 | Strong module design and security story |
| **Overall** | **10/10** | (after incorporating enhancements below) |

---

## Phase 1 — Azure Landing Zone (Highest Priority) ⭐⭐⭐⭐⭐

Enterprise environments start with a Landing Zone, not just a VNet.

### Add: `landing-zone/` directory

| Component | Purpose |
|-----------|---------|
| Management Group hierarchy | Organize subscriptions under a parent MG |
| Subscription Design | Separate Connectivity, Identity, Management, Workload subscriptions |
| Policy Assignments | Enterprise-scale policy set (not just 3 placeholder IDs) |
| RBAC | Role assignments at MG and subscription scope |
| Tagging Strategy | Enforcement via Azure Policy |
| Naming Standards | Enforced via policy and Terraform naming modules |
| Budgets | Per-subscription cost budgets with alert thresholds |
| Blueprint | Azure Blueprint or Terraform-equivalent landing zone |

### Expand Terraform modules

```
terraform/modules/
├── landingzone/
│   ├── management-groups.tf
│   ├── policy-set.tf
│   ├── rbac.tf
│   ├── budgets.tf
│   └── tags.tf
├── firewall/              # Azure Firewall Premium
├── natgateway/            # NAT Gateway for outbound
├── frontdoor/             # Azure Front Door Premium
├── trafficmanager/        # Traffic Manager for geo-routing
├── ddos/                  # DDoS Protection Plan
├── private-dns/           # Private DNS Resolver
└── monitor/               # Azure Monitor diagnostic settings
```

---

## Phase 2 — Enterprise Networking ⭐⭐⭐⭐⭐

Current: Hub-spoke with private cluster. Add the full enterprise network stack.

| Component | Purpose | Priority |
|-----------|---------|----------|
| Azure Firewall Premium | L3/L4 firewall, FQDN filtering, TLS inspection | High |
| DDoS Protection Plan | Standard tier, covers all public endpoints in VNet | High |
| NAT Gateway | Predictable outbound IP for AKS, avoids SNAT exhaustion | High |
| Private DNS Resolver | Custom DNS forwarding for hybrid scenarios | Medium |
| Azure Route Server | Dynamic routing between NVAs and VNet | Medium |
| ExpressRoute | Diagram + module for private connectivity to on-prem | Medium |
| VPN Gateway | Site-to-site for admin/ops access | Medium |
| Front Door Premium | Replace Standard with Premium for WAF + private link | Medium |

### Network Architecture Diagram (Enhanced)

```
Internet
    │
    ▼
Azure Front Door Premium (DDoS, WAF, CDN)
    │
    ▼
Azure Firewall Premium (FQDN filtering, TLS inspection)
    │
    ├──► Application Gateway WAF v2 (Ingress Subnet)
    │       │
    │       ▼
    │   NGINX Ingress Controller
    │       │
    │       ▼
    │   AKS Cluster (Private)
    │
    ├──► NAT Gateway (eastus2)
    │       │
    │       ▼
    │   AKS Outbound → predictable IP
    │
    └──► Private DNS Resolver
            │
            ▼
        Azure DNS + Custom Rules
```

---

## Phase 3 — Multi-Region DR ⭐⭐⭐⭐⭐

This is the #1 thing interviewers ask about that's currently missing.

### Architecture

```
East US 2 (Primary)
┌──────────────────────────────────────────┐
│  Production AKS Cluster                  │
│  ├── System Pool (3 nodes, zonal)        │
│  ├── User Pool (1-20, zonal)             │
│  └── Spot Pool (0-50, zonal)             │
│                                           │
│  ACR Premium (geo-replicated to West US)  │
│  Key Vault (geo-redundant)                │
│  Blob Storage (GRS)                       │
└──────────────────────────────────────────┘
          │                    ▲
          │ failover           │ standby
          ▼                    │
West US 2 (DR)
┌──────────────────────────────────────────┐
│  DR AKS Cluster (passive, minimal nodes) │
│  └── Ready to scale on demand            │
└──────────────────────────────────────────┘

Traffic Manager → routes to healthy region
```

### Document

- **RPO:** < 6 hours (Velero backup schedule, GRS storage)
- **RTO:** < 2 hours (cluster recreation + Velero restore + DNS cutover)
- **Failover procedure:** Automated via Traffic Manager health probes + manual promotion
- **Geo-redundant resources:**
  - ACR: Premium SKU with geo-replication
  - Storage: GRS for Velero backups
  - Key Vault: Geo-redundant with purge protection
  - Terraform state: GRS-enabled storage account

### Add: `docs/multi-region-dr.md`

| Section | Content |
|---------|---------|
| Architecture | Primary/DR topology, Traffic Manager routing |
| RPO/RTO Targets | Quantified recovery objectives |
| Failover Runbook | Step-by-step promotion/demotion |
| Failback Runbook | Safe reversal after primary recovery |
| Resource Geo-redundancy | Which resources are geo-replicated, which are regional |

---

## Phase 4 — Platform Engineering ⭐⭐⭐⭐⭐

Becoming a major hiring trend. Shows you think beyond "deploying clusters."

### Add: `platform/` directory

```
platform/
├── golden-paths/
│   ├── helm-chart-template/       # Standardized app chart structure
│   ├── ci-pipeline-template/      # Reusable GitHub Actions workflow
│   ├── dockerfile-template/       # Multistage, non-root, distroless
│   └── deployment-checklist.md    # What devs must provide
├── developer-portal/
│   └── backstage-config/           # Backstage scaffolding (optional)
├── self-service/
│   ├── terraform-modules/         # Service catalog modules
│   └── approval-workflows/         # PR-based deployment approvals
├── crossplane/                    # Optional: Crossplane providers
│   └── xrd-definitions/
└── platform-adrs/
    ├── adr-017-golden-paths.md
    ├── adr-018-backstage.md
    └── adr-019-crossplane.md
```

### Key Concept to Explain

> "Developers deploy applications without touching infrastructure. They use golden-path templates, self-service portals, and GitOps. The platform team owns the cluster, networking, and policy — but developers own their application manifests."

---

## Phase 5 — GitOps Improvements ⭐⭐⭐⭐⭐

### Current: FluxCD with Kustomize

### Add: Image Automation Controller

```
CI Build → Push to ACR
    │
    ▼
Flux Image Reflector Controller detects new tag
    │
    ▼
Creates Git commit with updated image tag
    │
    ▼
Flux Kustomize Controller deploys new tag
    │
    ▼
Cluster running new version
```

**Why this matters:** Eliminates the manual step of updating image tags in GitOps manifests. Fully automated pipeline from commit to running pod.

### Add to Terraform

```hcl
# terraform/modules/gitops/main.tf additions
resource "helm_release" "image_reflector" {
  name       = "image-reflector-controller"
  repository = "https://fluxcd-community.github.io/helm-charts"
  chart      = "image-reflector-controller"
  version    = "0.35.0"
}

resource "helm_release" "image_policy" {
  name       = "image-policy-controller"
  repository = "https://fluxcd-community.github.io/helm-charts"
  chart      = "image-policy-controller"
  version    = "0.35.0"
}
```

### Add to GitOps manifests

```yaml
# gitops/clusters/production/flux-system/image-repository.yaml
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImageRepository
metadata:
  name: aks-webapp
  namespace: flux-system
spec:
  image: aksprodacr.azurecr.io/aks-webapp
  interval: 1m
  secretRef:
    name: acr-auth
---
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImagePolicy
metadata:
  name: aks-webapp
  namespace: flux-system
spec:
  imageRepositoryRef:
    name: aks-webapp
  policy:
    semver:
      range: '1.x.x'
```

---

## Phase 6 — Supply Chain Security ⭐⭐⭐⭐⭐

### Current: Trivy + Cosign

### Full Pipeline

```
Build Docker Image
    │
    ▼
Generate SBOM (Syft or Trivy CycloneDX)
    │
    ▼
Trivy Scan (vulnerabilities + secrets + misconfigurations)
    │ FAIL on CRITICAL/HIGH ──► Block build
    ▼ PASS
Cosign Sign (keyless with Fulcio OR key-based)
    │
    ▼
Generate SLSA Provenance (optional but impressive)
    │
    ▼
Push to ACR (with trusted collection enabled)
    │
    ▼
Gatekeeper Admission Policy verifies:
    ├── Image is from approved registry (ACR only)
    ├── Image has valid Cosign signature
    ├── No critical/high CVEs (via Trivy results)
    └── Image tag is not :latest
```

### Add to CI pipeline

| Tool | Purpose | Where |
|------|---------|-------|
| Syft | SBOM generation (replace or supplement Trivy) | `.github/workflows/ci.yml` |
| SLSA Generator | Provenance attestation | `.github/workflows/ci.yml` |
| Sigstore/Fulcio | Keyless Cosign signing | `.github/workflows/ci.yml` |
| Gatekeeper K8sImagePolicy | Admission-time signature + registry verification | `terraform/modules/security/main.tf` |
| ACR Trusted Collections | Enforce trusted images at registry level | `terraform/modules/acr/main.tf` |

### ADR to add

- **ADR-017:** Why keyless Cosign signing with Fulcio
- **ADR-018:** Why Syft for SBOM generation

---

## Phase 7 — FinOps ⭐⭐⭐⭐⭐

Huge differentiator that almost no portfolio includes.

### Add: `docs/finops.md`

| Tool | Integration | Purpose |
|------|-------------|---------|
| Infracost | GitHub Actions PR comment | Shows cost delta before apply |
| Azure Cost Management | Terraform module + budget alerts | Azure-native cost tracking |
| Kubecost | Helm chart on AKS | Kubernetes-native cost allocation |
| Budget Alerts | Terraform `azurerm_cost_management_budget` | Alert at 50%, 80%, 100% |
| Cost Dashboard | Grafana dashboard | Team/department cost visibility |
| Spot Analysis | Terraform module | Identify workloads suited for Spot |

### Add to Terraform

```hcl
# terraform/modules/budget/main.tf
resource "azurerm_cost_management_budget" "monthly" {
  name          = "${var.name_prefix}-monthly-budget"
  scope         = azurerm_resource_group.main.id
  amount        = var.budget_amount
  time_grain    = "Monthly"

  notification {
    enabled       = true
    threshold     = 50
    threshold_type = "Actual"
    contact_emails = ["team@example.com"]
  }

  notification {
    enabled       = true
    threshold     = 80
    threshold_type = "Actual"
    contact_emails = ["team@example.com"]
  }
}
```

### ADR to add

- **ADR-019:** Why Spot pools + HPA/KEDA for cost optimization
- **ADR-020:** Why Infracost in CI pipeline

---

## Phase 8 — Kubernetes Reliability ⭐⭐⭐⭐⭐

Fill the gaps between "it deploys" and "it runs reliably at scale."

| Component | Current State | Action |
|-----------|--------------|--------|
| Cluster Autoscaler | Referenced in ADR-016 | Verify module config, add Terraform resource |
| KEDA | Referenced in ADR-016 | Add `helm_release` in monitoring module or create dedicated module |
| Vertical Pod Autoscaler | Not configured | Add VPA to Helm releases or GitOps manifests |
| Node Auto Provisioning | Not configured | Add `enable_node_autoprovisioning = true` to AKS module |
| Priority Classes | Not defined | Add PriorityClass manifests for system vs workload pods |
| Topology Spread Constraints | Partially defined | Enforce in app-chart deployment template |
| Startup Probes | Not enforced | Add to app-chart deployment template |
| Graceful Shutdown | Not enforced | Add preStop hook + terminationGracePeriodSeconds to app-chart |

### Add to `helm/app-chart/templates/`

- `priorityclass.yaml` — system-critical vs workload-default
- `verticalpodautoscaler.yaml` — VPA for right-sizing
- `startup-probe.yaml` — Add startup probe to deployment template
- `prestop-hook.yaml` — Graceful shutdown hook

---

## Phase 9 — Chaos Engineering ⭐⭐⭐⭐⭐

Very few portfolio projects include this. Major differentiator.

### Tools

| Tool | Purpose | Scope |
|------|---------|-------|
| Azure Chaos Studio | Managed chaos on Azure resources | AKS node failure, zone failure, network latency |
| Chaos Mesh | Kubernetes-native chaos | Pod kill, network partition, CPU hog, disk full |
| Litmus | Open-source chaos framework | Alternative to Chaos Mesh |

### Add: `docs/chaos-engineering.md`

| Experiment | Tool | What It Proves |
|-----------|------|----------------|
| Pod Failure | Chaos Mesh | HPA scales up, PDB ensures minimum availability |
| Node Failure | Chaos Studio | Cluster Autoscaler replaces node, pods reschedule |
| Network Partition | Chaos Mesh | Network policies hold, retries work, circuit breaker activates |
| Disk Failure | Chaos Mesh | Velero backup survives, data persists |
| Zone Failure | Chaos Studio | Pods redistribute to healthy zones, Topology Spread Constraints work |
| High CPU | Chaos Mesh | HPA triggers scaling, requests are maintained |

### Runbook format (add to `runbooks/`)

```
Experiment: Kill 50% of application pods
1. Deploy app with replicaCount: 5
2. Start chaos experiment: chaos-mesh pod-kill -n app -l app=aks-app -p 50
3. Observe: HPA detects CPU spike → scales to 8 replicas within 2 minutes
4. Observe: New pods pass readiness probe → service continues
5. Verify: Zero customer-visible errors
6. Stop chaos: chaos-mesh abort
7. Result: Self-healing confirmed
```

### Add to Terraform modules

- `chaos/` module — Azure Chaos Studio `chaos-target` and `chaos-experiment` resources

### ADR to add

- **ADR-021:** Why Chaos Mesh + Azure Chaos Studio for resilience validation

---

## Phase 10 — Observability Modernization ⭐⭐⭐⭐⭐

### Current stack → Modern stack

| Current | Modern | Why |
|---------|--------|-----|
| Prometheus | Prometheus + Mimir | Mimir for long-term, multi-cluster metrics at scale |
| Loki (scaffold only) | Loki (fully configured) | Log aggregation with labels for filtering |
| Grafana | Grafana | Keep — add more dashboards |
| Jaeger (scaffold only) | Tempo | Grafana Tempo is simpler to operate than Jaeger |
| OpenTelemetry Collector (partial) | OpenTelemetry Collector (complete) | Auto-instrumentation, OTLP everywhere |

### Target Architecture

```
┌─────────────────────────────────────────────────┐
│                 Data Collection                   │
│  OpenTelemetry SDK (app instrumentation)         │
│  Node Exporter + KSM + cAdvisor                  │
│  Fluent Bit (log shipping)                        │
│  NGINX Ingress Metrics                           │
└─────────────────────────────────────────────────┘
              │              │              │
              ▼              ▼              ▼
    ┌─────────────────────────────────────────┐
    │         OpenTelemetry Collector          │
    │  ┌───────────┐  ┌──────────┐  ┌──────┐ │
    │  │   OTLP    │  │ PromRD   │  │ Jaeg │ │
    │  │ Receiver  │→ │ Exporter │→ │ Expr │ │
    │  └───────────┘  └──────────┘  └──────┘ │
    └─────────────────────────────────────────┘
              │              │              │
              ▼              ▼              ▼
    ┌──────────────┐  ┌─────────────────┐  ┌──────────┐
    │   Prometheus  │  │   Loki          │  │  Tempo   │
    │   (or Mimir)  │  │   (logs)        │  │  (traces)│
    └──────────────┘  └─────────────────┘  └──────────┘
              │              │              │
              └──────────────┼──────────────┘
                             ▼
                    ┌─────────────────┐
                    │     Grafana      │
                    │  Metrics + Logs  │
                    │  + Traces (3-pillars)│
                    └─────────────────┘
```

### Observability ADRs to add

| ADR | Decision |
|-----|----------|
| ADR-022 | Mimir vs Prometheus for long-term storage |
| ADR-023 | Grafana Tempo vs Jaeger for trace storage |
| ADR-024 | Loki vs Elasticsearch for log aggregation |
| ADR-025 | OpenTelemetry auto-instrumentation standard |

---

## Phase 11 — AI Operations ⭐⭐⭐⭐⭐

A standout feature. Almost nobody puts AI/AIOps in a portfolio project.

### Add: `docs/ai-operations.md`

| Feature | Tool | Purpose |
|---------|------|---------|
| Log Anomaly Detection | Azure Monitor + Kusto queries | Detect unusual patterns in logs |
| Automatic Incident Summary | Azure OpenAI / GPT-4 | Generate runbook suggestions from alerts |
| Copilot for AKS | GitHub Copilot + Azure AI | AI-assisted cluster troubleshooting |
| Kusto AI queries | Azure Monitor / Log Analytics | Natural language log queries |
| Azure OpenAI integration | Azure OpenAI Service | Chatbot for ops dashboard |

### Example AI-assisted incident flow

```
Alert: HighNodeCPU fires
    │
    ▼
Azure OpenAI analyzes last 30 min of logs
    │
    ▼
Generates incident summary:
    "Node ip-10-0-1-42 experiencing sustained CPU pressure.
     Suspected: runaway cron job in 'batch' namespace.
     Recommendation: kubectl top pods -n batch, review CronJob schedule."
    │
    ▼
Ops engineer gets AI-suggested remediation
    instead of raw metrics dump
```

### Interview talking point

> "I integrated Azure OpenAI into the observability stack so alerts don't just fire — they generate actionable summaries that reduce MTTR."

---

## Phase 12 — Terraform Module Expansion ⭐⭐⭐⭐⭐

Aim for 20–25 reusable modules.

### Current: 10 modules

### Target: 25 modules

```
terraform/modules/
├── networking/               ✅ exists
├── acr/                      ✅ exists
├── keyvault/                 ✅ exists
├── identity/                 ✅ exists
├── aks/                      ✅ exists
├── security/                 ✅ exists
├── monitoring/               ✅ exists
├── gitops/                   ✅ exists
├── backup/                   ✅ exists
├── landingzone/              ⬜ add — MG hierarchy, subscriptions, policy set
├── firewall/                 ⬜ add — Azure Firewall Premium
├── natgateway/               ⬜ add — NAT Gateway for outbound
├── frontdoor/                ⬜ add — Front Door Premium
├── trafficmanager/           ⬜ add — Traffic Manager for geo-routing
├── ddos/                     ⬜ add — DDoS Protection Plan
├── private-dns/              ⬜ add — Private DNS Resolver
├── monitor/                  ⬜ add — Diagnostic settings, Log Analytics
├── alerts/                   ⬜ add — Metric alerts, action groups
├── diagnostics/              ⬜ add — Resource-level diagnostic settings
├── budget/                   ⬜ add — Cost budgets with alert thresholds
├── rbac/                     ⬜ add — Role assignments at subscription scope
├── policies/                 ⬜ add — Custom Azure Policy definitions
├── chaos/                    ⬜ add — Chaos Studio experiments
├── cost-management/          ⬜ add — Budget alerts, cost analysis
└── secrets/                  ⬜ add — Key Vault secret management patterns
```

---

## Phase 13 — Enterprise CI/CD ⭐⭐⭐⭐⭐

### Current: ci.yml, terraform.yml, deploy.yml, drift.yml

### Add to `.github/workflows/`

| Workflow | Purpose |
|----------|---------|
| `codeql.yml` | CodeQL security scanning for IaC |
| `dependabot.yml` | Auto-update Terraform provider versions |
| `renovate.yml` | Automated Helm chart and dependency updates |
| `opa-validation.yml` | Validate Gatekeeper policies, OPA |
| `terraform-docs.yml` | Auto-generate module README from variables/outputs |
| `tfsec.yml` | Additional IaC security scanner |
| `sonarqube.yml` | Code quality analysis |
| `release-notes.yml` | Auto-generate release notes from PRs |

### Add to CI matrix

```yaml
# .github/workflows/ci.yml additions
- name: OPA Validation
  run: opa eval -d policies/ -i manifest.yaml "data.kubernetes.deny"
- name: Terraform Docs
  run: terraform-docs markdown table --output-file README.md ./modules/networking
- name: CodeQL
  uses: github/codeql-action/analyze@v3
```

---

## Phase 14 — Testing ⭐⭐⭐⭐⭐

Add automated testing at every layer.

| Layer | Tool | What It Tests |
|-------|------|---------------|
| IaC unit tests | **Terratest** (Go) | Module outputs, resource creation, networking validation |
| IaC plan tests | **terraform test** (`.tftest.hcl`) | Plan outputs, count checks, value assertions |
| Helm chart tests | **helm-unittest** | Template rendering, values validation |
| K8s manifest tests | **kubeconform** | Schema validation, YAML correctness |
| Integration tests | **Terratest** | End-to-end: deploy module → verify in live Azure |
| E2E tests | **kuttl** or **pytest** | Deploy app → smoke test → scale → delete |
| Smoke tests | `scripts/smoke-test.sh` ✅ | Post-deployment validation |
| Performance tests | **k6** or ** vegeta** | Load test ingress, measure p95 latency |
| Load tests | **JMeter** | Sustained load, spike testing |
| Chaos tests | **Chaos Mesh** | Resilience validation (see Phase 9) |

### Example `terraform test` (`.tftest.hcl`)

```hcl
run "networking_vnet_created" {
  command = plan

  assert {
    condition     = output.vnet_id != ""
    error_message = "VNet should be created"
  }
}

run "subnet_count" {
  command = plan

  assert {
    condition     = length(output.subnet_ids) == 5
    error_message = "Should have exactly 5 subnets"
  }
}
```

### Example `helm-unittest` test

```yaml
# helm/monitoring/tests/prometheus_test.yaml
suite: Prometheus installation
templates:
  - templates/prometheus.yaml
tests:
  - it: creates Prometheus with 1 replica
    set:
      prometheus.enabled: true
    asserts:
      - isKind:
          of: StatefulSet
      - equal:
          path: spec.replicas
          value: 1
```

---

## Phase 15 — Expand Architecture Decision Records ⭐⭐⭐⭐⭐

### Current: 16 ADRs → Target: 25+ ADRs

| # | Topic | Status |
|---|-------|--------|
| 017 | Azure CNI Overlay vs Kubenet vs Cilium | To add |
| 018 | FluxCD vs ArgoCD | To add |
| 019 | Managed Identity vs Service Principal | To add |
| 020 | Azure Firewall vs NSGs-only | To add |
| 021 | Grafana vs Azure Monitor dashboards | To add |
| 022 | Loki vs Elasticsearch vs Log Analytics logs | To add |
| 023 | Private Cluster vs Public with API restriction | To add |
| 024 | App Gateway vs NGINX vs Gateway API | To add |
| 025 | Gateway API vs NGINX Ingress (future) | To add |
| 026 | Helm vs Kustomize vs plain YAML | To add |
| 027 | Infracost in CI pipeline | Phase 7 |
| 028 | Chaos Mesh + Azure Chaos Studio | Phase 9 |
| 029 | Mimir for long-term metrics | Phase 10 |
| 030 | Grafana Tempo vs Jaeger | Phase 10 |
| 031 | Azure OpenAI for AI Operations | Phase 11 |
| 032 | Golden Path templates for Platform Engineering | Phase 4 |
| 033 | SLSA provenance for supply chain | Phase 6 |
| 034 | Crossplane vs Terraform for platform layer | Phase 4 |
| 035 | VPA conservative mode vs aggressive | Phase 8 |
| 036 | Node Auto Provisioning vs fixed node pools | Phase 8 |

---

## Phase 16 — Documentation Expansion ⭐⭐⭐⭐⭐

### Current docs structure

```
docs/
├── architecture.md          ✅
├── networking.md            ✅
├── security.md              ✅
├── gitops.md                ✅
├── monitoring.md            ✅
├── runbooks/
│   ├── disaster-recovery.md ✅
│   └── incident-response.md ✅
├── decisions/
│   └── adr-index.md         ✅ (16 ADRs)
└── diagrams/                ⬜ add actual exported diagrams
```

### Target docs structure

```
docs/
├── architecture.md              ✅ — expand with multi-region diagram
├── networking.md                ✅ — add Firewall, NAT Gateway, Private DNS Resolver
├── security.md                  ✅ — expand with supply chain + Chaos sections
├── gitops.md                    ✅ — add Image Automation section
├── monitoring.md                ✅ — add OpenTelemetry, Mimir, Tempo sections
├── finance/
│   └── finops.md                ⬜ — Infracost, Kubecost, budgets
├── ai-operations.md             ⬜ — Log anomaly detection, AI incident summaries
├── platform/
│   ├── developer-guide.md       ⬜ — How devs deploy apps using golden paths
│   ├── platform-guide.md        ⬜ — Cluster lifecycle, upgrades, maintenance
│   ├── operations.md            ⬜ — Day-2 operations, scaling, patching
│   ├── upgrade-guide.md         ⬜ — AKS version upgrades, Terraform upgrades
│   ├── cost-optimization.md     ⬜ — Rightsizing, Spot analysis, budget management
│   └── troubleshooting.md       ⬜ — Common issues, debug commands
├── runbooks/
│   ├── disaster-recovery.md     ✅ — extend with multi-region
│   ├── incident-response.md     ✅ — extend with AI-assisted triage
│   ├── chaos-experiments.md     ⬜ — Runbooks for each chaos scenario
│   └── failover.md              ⬜ — Primary → DR, failback
└── decisions/
    └── adr-index.md             ✅ — expand to 25+ ADRs
```

---

## Phase 17 — Portfolio Enhancement ⭐⭐⭐⭐⭐

### Add a "Project Metrics" section to README.md

```markdown
## Project Metrics

| Metric | Count |
|--------|-------|
| Terraform modules | 25 |
| Terraform resources | 300+ |
| Kubernetes manifests | 150+ |
| Helm templates | 50+ |
| GitHub Actions workflows | 20+ |
| Prometheus alert rules | 40+ |
| Grafana dashboards | 30+ |
| Architecture Decision Records | 25+ |
| Runbooks | 15 |
| Azure services integrated | 20+ |
| IaC test coverage | Terratest + terraform test + helm-unittest |
| Secrets in code | 0 |
```

### Why this matters

Recruiters and engineering managers scan repos in 30 seconds. Measurable scope communicates: "I built something big, organized, and production-grade."

---

## Phase 18 — GitHub Badges ⭐⭐⭐⭐⭐

Add to `README.md` for immediate visual credibility:

```markdown
![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.7-7B42BC)
![AKS](https://img.shields.io/badge/AKS-1.30-0078D4)
![Azure](https://img.shields.io/badge/Azure-0078D4?logo=microsoftazure)
![FluxCD](https://img.shields.io/badge/FluxCD-v2.2-6366F1)
![Helm](https://img.shields.io/badge/Helm-3.14-0F1689)
![GitHub%20Actions](https://img.shields.io/badge/GitHub%20Actions-2088FF?logo=githubactions)
![OpenTelemetry](https://img.shields.io/badge/OpenTelemetry-000000?logo=opentelemetry)
![Trivy](https://img.shields.io/badge/Trivy-Scanner-4638E4)
![Cosign](https://img.shields.io/badge/Cosign-Signing-000000)
![License](https://img.shields.io/badge/License-MIT-green)
![Last%20Commit](https://img.shields.io/github/last-commit/your-org/aks-production-blueprint)
![Build%20Status](https://img.shields.io/github/actions/workflow/status/your-org/aks-production-blueprint/ci.yml)
![CodeQL](https://img.shields.io/codeql/code-scan/your-org/aks-production-blueprint)
```

---

## Phase 19 — Future Roadmap

```
✔ Phase 1  — Landing Zone
✔ Phase 2  — AKS Cluster
✔ Phase 3  — GitOps (FluxCD)
✔ Phase 4  — Security (Workload Identity, Policy as Code)
✔ Phase 5  — Monitoring (Prometheus, Grafana)
✔ Phase 6  — CI/CD (GitHub Actions, drift detection)
⬜ Phase 7  — Multi-Region DR (Traffic Manager, geo-redundant ACR)
⬜ Phase 8  — Enterprise Networking (Firewall, NAT, Private DNS Resolver)
⬜ Phase 9  — Platform Engineering (golden paths, self-service)
⬜ Phase 10 — FinOps (Infracost, Kubecost, budgets)
⬜ Phase 11 — AI Operations (log anomaly detection, AI insights)
⬜ Phase 12 — Chaos Engineering (Chaos Mesh, Azure Chaos Studio)
⬜ Phase 13 — Supply Chain Security (SLSA, SBOM, admission verification)
⬜ Phase 14 — Observability Modernization (Mimir, Loki, Tempo)
⬜ Phase 15 — Testing (Terratest, terraform test, helm-unittest, KUTTL)
⬜ Phase 16 — ADR Expansion (16 → 25+)
⬜ Phase 17 — Documentation Completion (platform guides, cost optimization)
⬜ Phase 18 — Terraform Module Expansion (10 → 25 modules)
```

---

## Implementation Priority

For maximum interview impact, implement in this order:

| Priority | Phase | Impact | Effort |
|----------|-------|--------|--------|
| 1 | Multi-Region DR | ★★★★★ | Medium |
| 2 | Landing Zone | ★★★★★ | High |
| 3 | Platform Engineering | ★★★★★ | Medium |
| 4 | FinOps | ★★★★★ | Low |
| 5 | GitOps Image Automation | ★★★★★ | Low |
| 6 | Supply Chain Security | ★★★★★ | Medium |
| 7 | Chaos Engineering | ★★★★★ | Medium |
| 8 | Chaos Engineering | ★★★★★ | Medium |
| 9 | Observability Modernization | ★★★★★ | High |
| 10 | Testing | ★★★★★ | High |
| 11 | AI Operations | ★★★★★ | Medium |
| 12 | Enterprise CI/CD | ★★★★☆ | Low |
| 13 | Terraform Module Expansion | ★★★★★ | High |
| 14 | ADR Expansion | ★★★★☆ | Medium |
| 15 | Documentation | ★★★★☆ | Medium |
| 16 | Portfolio Metrics | ★★★★☆ | Low |
| 17 | GitHub Badges | ★★★☆☆ | Low |
| 18 | K8s Reliability (VPA, Priority Classes) | ★★★★☆ | Low |
| 19 | Roadmap | ★★★☆☆ | Low |
