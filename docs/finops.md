# FinOps — Cloud Cost Optimization

This blueprint incorporates cost visibility and optimization at every layer: Terraform-provisioned budgets, Kubernetes-native cost allocation, and CI-integrated cost estimation.

## Cost Management Tools

| Tool | Integration Point | Purpose |
|------|-------------------|---------|
| **Infracost** | GitHub Actions PR comments | Shows Terraform cost delta before `apply` — developers see cost impact in PR reviews |
| **Azure Cost Management** | Terraform `budget` module | Subscription and RG-scoped budgets with 50%, 80%, 100% alerts |
| **Kubecost** | Helm chart on AKS | Kubernetes-native cost allocation per namespace, deployment, and label |
| **Spot VM Analysis** | Terraform AKS module | Identifies workloads suitable for Spot (60-80% savings vs on-demand) |
| **Rightsizing** | AKS monitoring + VPA | Vertical Pod Autoscaler right-sizes requests/limits based on actual usage |

## Budget Configuration

Budgets are provisioned via the `terraform/modules/budget` module:

- **Subscription-level budget** — Monthly ceiling with email alerts at 50%, 80%, 100%
- **Per-RG budgets** — Connectivity, Identity, Management, Workload RGs each have individual budgets
- **Action Group integration** — Budget alerts route to PagerDuty / Teams via Action Groups

## Cost Dashboard (Grafana)

Pre-built Grafana dashboards visualize:

- Daily/monthly spend by resource group and Azure service
- Cost per namespace and deployment (Kubecost data)
- Spot vs on-demand node pool savings
- Unused resource detection (unattached disks, idle load balancers)
- Reserved Instance vs Pay-As-You-Go recommendation engine

## Cost Optimization Strategies

### 1. Spot Node Pools

AKS spot node pools run on Azure's surplus capacity at 60-80% discount. The blueprint defines:

- Spot pool with priority `Spot` and eviction policy `Deallocate`
- Cluster Autoscaler handles spot node eviction gracefully
- HPA + KEDA scale out when spot nodes are reclaimed

### 2. Vertical Pod Autoscaler (VPA)

VPA continuously analyzes container resource usage and recommends optimal CPU/memory requests. This prevents:

- Over-provisioning (wasted money)
- Under-provisioning (performance degradation → remediation costs)

### 3. Rightsizing Alerts

Prometheus alerts detect:

- Pods using < 20% of requested CPU for > 1 hour (over-requested)
- Pods hitting CPU limits frequently (under-requested)
- Node pool utilization consistently below 30%

### 4. Infracost in CI

Every Terraform PR gets an Infracost comment showing the monthly cost delta:

```
💰 Infracost: +$1,240/month

Resource changes:
  + azurerm_firewall                 +$540/month
  + azurerm_nat_gateway              +$45/month
  ~ azurerm_kubernetes_node_pool     +$655/month (scale: 3→5)

Compare at: https://dashboard.infracost.io/...
```

## FinOps Governance

| Practice | Implementation |
|----------|----------------|
| Budget alerts at 50%, 80%, 100% | `budget` module + Action Group |
| Cost shown before deployment | Infracost + terraform-docs |
| Tag-based cost allocation | Azure Policy enforces `cost-center` tag |
| Monthly cost reviews | Automated CSV export from Cost Management |
| Anomaly detection | Azure Cost Management anomaly alerts |
| Savings recommendations | Azure Advisor + Reserved Instance suggestions |

## Cost Comparison: Spot vs On-Demand

| Node Type | Cost (per node, D4s v5) | Use Case |
|-----------|--------------------------|----------|
| On-Demand | ~$140/month | System pool, critical workloads |
| Spot | ~$35/month (75% savings) | Batch jobs, CI/CD runners, dev/test |
| Reserved (1yr) | ~$100/month | Workloads running 24/7 |

## Interview Talking Point

> "I implemented FinOps as a first-class concern — not an afterthought. The project has budget alerts, a cost dashboard, Infracost in CI, and Spot pools. When an engineer opens a PR that adds a Firewall, they see the $540/month cost impact before merging. That's how you prevent cloud waste at scale."
