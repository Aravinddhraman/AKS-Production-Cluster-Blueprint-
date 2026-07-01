# Architecture Decision Records

This directory records key technology and design decisions for the AKS Production Blueprint.

## ADR Index

| # | Title | Status | Date |
|---|-------|--------|------|
| 000 | Record Architecture Decisions | Accepted | 2026-06-29 |
| 001 | Terraform for Infrastructure | Accepted | 2026-06-29 |
| 002 | AKS with Azure CNI + Calico | Accepted | 2026-06-29 |
| 003 | Private AKS Cluster | Accepted | 2026-06-29 |
| 004 | Workload Identity over Service Account Keys | Accepted | 2026-06-29 |
| 005 | FluxCD for GitOps | Accepted | 2026-06-29 |
| 006 | Kustomize for Environment Overlays | Accepted | 2026-06-29 |
| 007 | NGINX Ingress over AGIC | Accepted | 2026-06-29 |
| 008 | cert-manager + Let's Encrypt | Accepted | 2026-06-29 |
| 009 | External Secrets Operator over Direct Key Vault | Accepted | 2026-06-29 |
| 010 | Prometheus + Grafana over Azure Monitor | Accepted | 2026-06-29 |
| 011 | OpenTelemetry for Distributed Tracing | Accepted | 2026-06-29 |
| 012 | Azure Front Door + Application Gateway WAF | Accepted | 2026-06-29 |
| 013 | Velero for Backup | Accepted | 2026-06-29 |
| 014 | Trivy + Cosign for Image Security | Accepted | 2026-06-29 |
| 015 | Zonal Node Pools with Topology Spread Constraints | Accepted | 2026-06-29 |
| 016 | Spot Instance + HPA/KEDA Autoscaling | Accepted | 2026-06-29 |
| 017 | Azure CNI Overlay vs Kubenet vs Cilium | Accepted | 2026-07-01 |
| 018 | FluxCD vs ArgoCD | Accepted | 2026-07-01 |
| 019 | Managed Identity vs Service Principal | Accepted | 2026-07-01 |
| 020 | Azure Firewall vs NSGs-Only | Accepted | 2026-07-01 |
| 021 | Grafana vs Azure Monitor Dashboards | Accepted | 2026-07-01 |
| 022 | Loki vs Elasticsearch vs Log Analytics | Accepted | 2026-07-01 |
| 023 | Multi-Region DR with Traffic Manager | Accepted | 2026-07-01 |
| 024 | Azure OpenAI for AI-Assisted Operations | Accepted | 2026-07-01 |
| 025 | Keyless Cosign Signing with Fulcio and SLSA | Accepted | 2026-07-01 |

---

## ADR-001: Terraform for Infrastructure as Code

**Status:** Accepted
**Date:** 2026-06-29

### Context

We need an IaC tool to provision and manage Azure infrastructure. Options considered: Terraform, Bicep, Pulumi, Azure ARM templates.

### Decision

Use **Terraform** with HashiCorp Configuration Language (HCL).

### Rationale

| Factor | Terraform | Bicep | Pulumi | ARM |
|--------|-----------|-------|--------|-----|
| Cloud agnostic | ✅ | ❌ | ✅ | ❌ |
| Module ecosystem | ✅ Rich | ✅ Good | ✅ Good | ❌ Limited |
| State management | ✅ Remote state S3/Az | ❌ N/A | ✅ Pulumi Cloud | ❌ N/A |
| Team familiarity | ✅ High | ⚠️ Medium | ⚠️ Medium | ❌ Low |
| Enterprise adoption | ✅ Very high | ✅ Azure-only | ⚠️ Growing | ⚠️ Legacy |

**Key advantages for our use case:**
- Remote state locking via Azure Storage (critical for team collaboration)
- Mature AKS, Key Vault, ACR modules in Terraform Registry
- `terraform plan` provides clear preview before changes
- Well-understood in Azure DevOps/SRE interview contexts

### Consequences

- **Positive:** Industry-standard, large ecosystem, clear planning workflow
- **Negative:** State file must be backed up and secured; drift detection requires `terraform plan`
- **Mitigation:** State in GRS-enabled Storage with `purge_protection_enabled` and soft delete

---

## ADR-002: AKS with Azure CNI + Calico

**Status:** Accepted
**Date:** 2026-06-29

### Context

AKS supports three networking modes: Kubenet, Azure CNI (no overlay), and Azure CNI with overlay. We also need network policy enforcement.

### Decision

Use **Azure CNI** with **Calico** for network policy enforcement.

### Rationale

- Kubenet: No pod IPs in VNet, NAT overhead, simpler but limited
- Azure CNI (no overlay): Pods get VNet IPs but risk subnet exhaustion (1 IP per pod)
- Azure CNI (no overlay) with Calico: Full VNet integration + network policies
- Azure CNI + Cilium overlay: Best performance but Cilium still maturing for eBPF on AKS

**Chosen: Azure CNI + Calico** because:
1. Pods get real VNet IPs (essential for private endpoints, NSG rules)
2. Calico is mature, well-documented, AKS-native
3. nsg_application_security_groups can segment node pools

---

## ADR-003: Private AKS Cluster

**Status:** Accepted
**Date:** 2026-06-29

### Context

AKS API server is public by default, exposing it to potential attacks.

### Decision

Enable **private cluster** (`private_cluster_enabled = true`) with:
- No public FQDN (`private_cluster_public_fqdn_enabled = false`)
- Private FQDN enabled
- API server accessible only via private endpoint
- Optional authorized IP ranges for jumpbox access

### Rationale

- API server contains full cluster state — should not be internet-accessible
- Private DNS zone (`privatelink.<region>.azmk8s.io`) resolves privately
- Compliant with Zero Trust and CIS Kubernetes Benchmark §1.10.1
- Reduces attack surface to nil from external networks

---

## ADR-004: Workload Identity over Service Account Keys

**Status:** Accepted
**Date:** 2026-06-29

### Context

Pods need to access Azure resources (Key Vault, ACR, Storage). Traditional approach uses service principal secrets stored in K8s Secrets.

### Decision

Use **Azure AD Workload Identity** with OIDC federation.

### Rationale

- No long-lived credentials in Kubernetes
- Tokens expire in 1 hour, auto-refreshed by Kubelet
- Eliminates secret rotation burden
- Federated credentials link K8s service accounts to Azure managed identities
- Compliant with CIS §5.4.1 (no hard-coded credentials)

---

## ADR-005: FluxCD for GitOps

**Status:** Accepted
**Date:** 2026-06-29

### Context

How should deployments to AKS be managed? Options: Helm-based from CI, ArgoCD, FluxCD, manual kubectl.

### Decision

Use **FluxCD** as the GitOps engine.

### Rationale

| Factor | FluxCD | ArgoCD | Helm-only CI |
|--------|--------|--------|-------------|
| CNCF graduation | ✅ | ✅ | N/A |
| Kustomize native | ✅ | ✅ | ❌ |
| Multi-tenancy | ✅ | ✅ | ❌ |
| Image automation | ✅ Auto-update tags | ⚠️ Manual | ❌ |
| Azure integration | ✅ Good | ✅ Good | ⚠️ Varies |
| Bootstrap complexity | ✅ One command | ⚠️ More setup | N/A |
| Reconciliation model | ✅ Pull (cluster-initiated) | ✅ Pull | ❌ Push (CI-initiated) |

**Chosen: FluxCD** because:
- CNCF-graduated, backed by Weaveworks
- Kustomize + Helm controllers in one tool
- Image automation: auto-updates deployment tags when new images land in ACR
- Single bootstrap command connects GitOps repo to cluster
- Pull model means CI never needs cluster credentials

---

## ADR-006: Kustomize for Environment Overlays

**Status:** Accepted
**Date:** 2026-06-29

### Context

How to manage different configurations across dev/staging/prod environments?

### Decision

Use **Kustomize** (built into `kubectl`) for environment overlays over a shared base.

### Rationale

- Template-free (unlike Helm values files that can silently change behavior)
- Base manifests are plain Kubernetes YAML — visible, reviewable
- Overlays apply patches (replicas, resources, ingress domain) per environment
- `kubectl apply -k` works without any tooling installed
- Works seamlessly with FluxCD's Kustomize controller

---

## ADR-007: NGINX Ingress over Application Gateway Ingress Controller

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need an ingress controller for AKS. Options: NGINX Ingress Controller, AGIC (Application Gateway Ingress Controller), Istio/Helm-based.

### Decision

Deploy **NGINX Ingress Controller** inside the cluster, fronted by **Azure Application Gateway WAF v2**.

### Rationale

- NGINX: battle-tested, feature-rich, supports canary, rewrite, rate-limiting natively
- Application Gateway: WAF rules, auto-scaling, SSL termination at edge
- AGIC ties AKS ingress to App Gateway but limits feature access (no canary annotations)
- **Best of both:** App Gateway handles TLS + WAF; NGINX handles internal routing + canary

---

## ADR-008: cert-manager + Let's Encrypt

**Status:** Accepted
**Date:** 2026-06-29

### Context

TLS certificates need to be issued and renewed automatically for ingress endpoints.

### Decision

Use **cert-manager** with **Let's Encrypt** (ACME HTTP-01 or DNS-01 challenge).

### Rationale

- cert-manager is the Kubernetes-native certificate management standard
- Auto-renews certificates 30 days before expiry
- Supports ACME (Let's Encrypt), Venafi, Vault, self-signed
- DNS-01 challenge works with Azure DNS + ExternalDNS
- No manual cert upload to Application Gateway (AGW can reference K8s secrets)

---

## ADR-009: External Secrets Operator over Direct Key Vault Access

**Status:** Accepted
**Date:** 2026-06-29

### Context

Pods need secrets from Key Vault. Options: mount Key Vault as CSI volume, ESO, app-side SDK access.

### Decision

Use **External Secrets Operator (ESO)** to sync Key Vault secrets into Kubernetes Secrets.

### Rationale

- CSI volume mounts are GPv2 only, limited to specific Key Vault secret types
- ESO supports Key Vault references, rotation, multiple secret stores
- K8s-native: standard `Secret` resource, works with all deployments
- Automatic rotation (30-day cycle) without pod restarts
- Decouples Azure Key Vault from application code

---

## ADR-010: Prometheus + Grafana over Azure Monitor

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need metrics collection and visualization. Options: Azure Monitor (native), Prometheus + Grafana, Datadog, New Relic.

### Decision

Use **Prometheus + Grafana** as the primary monitoring stack, with Azure Monitor as secondary.

### Rationale

- Prometheus is the CNCF standard for Kubernetes metrics
- Rich ecosystem of exporters (node_exporter, kube-state-metrics, cAdvisor)
- Grafana dashboards are portable, shareable, well-documented
- Alertmanager supports multi-channel routing (Teams, Slack, PagerDuty)
- Azure Monitor integration kept for Azure-native alerting (emails, SMS via Action Groups)

---

## ADR-011: OpenTelemetry for Distributed Tracing

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need distributed tracing across microservice calls. Options: Jaeger, Zipkin, OpenTelemetry, commercial APMs.

### Decision

Use **OpenTelemetry Collector** → **Jaeger / Grafana Tempo** for trace storage.

### Rationale

- OpenTelemetry is the CNCF standard (replacing OpenTracing + OpenCensus)
- Vendor-agnostic: can export to Jaeger, Tempo, Datadog, Honeycomb
- Auto-instrumentation for Node.js, Python, Go reduces code changes
- Traces linked to Prometheus metrics via trace_id labels

---

## ADR-012: Azure Front Door + Application Gateway WAF

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need L7 ingress with DDoS protection and WAF. Options: Front Door only, App Gateway only, both.

### Decision

Use **Azure Front Door Standard/Premium** → **Application Gateway WAF v2** → **NGINX Ingress**.

### Rationale

- Front Door: Global load balancing, DDoS Standard, WAF, CDN, caching
- App Gateway: Regional WAF with OWASP rules, autoscale, path-based routing
- NGINX: Kubernetes-native ingress with canary, rate-limiting, rewrite
- Front Door handles anycast IP + geo-routing; App Gateway handles regional WAF
- Defense in depth at every layer

---

## ADR-013: Velero for Backup

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need to backup and restore AKS cluster resources including PVs. Options: Velero, custom scripts, Azure Backup.

### Decision

Use **Velero** with Azure Blob Storage as backup target.

### Rationale

- CSI driver snapshots for PVs (consistent, application-aware)
- Backs up all namespaces, Secrets, ConfigMaps, CRDs
- Supports scheduled backups with retention policies
- Geo-redundant Blob Storage for backup durability
- Proven for DR scenarios with documented RTO/RPO targets

---

## ADR-014: Trivy + Cosign for Image Security

**Status:** Accepted
**Date:** 2026-06-29

### Context

Container images need vulnerability scanning and supply chain integrity. Options: Trivy, Snyk, Grype, none.

### Decision

Use **Trivy** for scanning and **Cosign** for image signing.

### Rationale

- Trivy: CNCF project, scans for vulnerabilities, secrets, misconfigurations
- Cosign: CNCF project, signs images with keyless (Fulcio) or key-based signing
- Gatekeeper can enforce admission based on image signature
- SBOM generation built into Trivy
- CI integration: fail build on critical/high CVEs

---

## ADR-015: Zonal Node Pools with Topology Spread Constraints

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need HA across Availability Zones. Options: Zone-redundant VMSS (zonal), Zone-resilient (AZ-spread).

### Decision

Use **zonal node pools** (`availability_zones = [1, 2, 3]`) with **Topology Spread Constraints** at the deployment level.

### Rationale

- Each node pool explicitly spans all availability zones
- Topology Spread Constraints distribute pods evenly across zones
- Pod Disruption Budgets enforce minimum availability during updates
- If an AZ fails: Karpenter/Cluster Autoscaler creates nodes in remaining AZs
- More predictable than random AZ placement

---

## ADR-016: Spot Instance + HPA/KEDA Autoscaling

**Status:** Accepted
**Date:** 2026-06-29

### Context

Need cost optimization for non-critical workloads. Options: On-demand only, Spot/Virtual Nodes, Serverless.

### Decision

Use **Spot node pools** (capacity-optimized eviction policy) with **HPA + KEDA** for workload autoscaling.

### Rationale

- Spot nodes: 60-80% cost savings for fault-tolerant workloads
- Capacity-optimized eviction: Spot nodes are chosen from the pool with most available capacity (fewer evictions)
- HPA scales pods based on CPU/memory metrics
- KEDA scales from zero based on external metrics (queue length, HTTP traffic, cron)
- Critical workloads (system pods, databases) run on on-demand nodes only

### Evidence

- `Azure/terraform/modules/aks/` — Node pool configuration module scaffolded
- `Azure/helm/monitoring/` — KEDA + HPA Helm values scaffolded
- `Azure/terraform/modules/security/` — Policy-as-code module scaffolded
