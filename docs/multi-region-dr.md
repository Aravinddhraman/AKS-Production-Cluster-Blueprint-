# Multi-Region Disaster Recovery

This blueprint implements a active-passive multi-region DR strategy using Traffic Manager for geo-routing, geo-redundant Azure services, and runbook-driven failover/failback procedures.

## Architecture

```
Internet
    │
    ▼
Traffic Manager (geo-routing, health probes)
    │
    ├──► East US 2 (Primary)                    West US 2 (DR)
    │       Production AKS                          DR AKS (standby)
    │       ├── System Pool (3 nodes)                └── Min nodes, scales on demand
    │       ├── User Pool (1-20 nodes)
    │       └── Spot Pool (0-50 nodes)
    │
    │       ACR Premium (geo-replicated)
    │       Key Vault (geo-redundant)
    │       Blob Storage (GRS)
    │
    └── Health probes detect primary failure
          ↓
          Traffic Manager routes 100% to West US 2
```

## Recovery Objectives

| Metric | Target | How Achieved |
|--------|--------|-------------|
| **RPO** | < 6 hours | Velero backup every 6 hours + GRS storage replication |
| **RTO** | < 2 hours | DR cluster pre-provisioned; Traffic Manager DNS cutover; Velero restore |
| **Data durability** | 99.999999999% (11 nines) | GRS storage, geo-replicated ACR, geo-redundant Key Vault |

## Geo-Redundant Resources

| Resource | Strategy | SKU |
|----------|----------|-----|
| **ACR** | Premium with geo-replication to West US 2 | Premium |
| **Blob Storage** | GRS (geo-redundant storage) | Standard_GRS |
| **Key Vault** | Geo-redundant with purge protection | Standard |
| **Terraform State** | GRS-enabled storage account | Standard_GRS |
| **AKS** | Active-passive: West US 2 cluster ready but scaled to 1 node | Standard_D2s_v5 (min) |

## Traffic Manager Configuration

Traffic Manager performs health probes against the primary region's ingress endpoint:

```hcl
# terraform/modules/trafficmanager/main.tf
resource "azurerm_traffic_manager_profile" "production" {
  name                = "contoso-tm-prod"
  traffic_routing_method = "Priority"  # Primary gets priority 1, DR gets priority 2

  monitor_config {
    protocol = "HTTPS"
    path     = "/healthz"
    interval = 30
  }
}

resource "azurerm_traffic_manager_azure_endpoint" "primary" {
  name     = "eastus2-primary"
  priority = 1  # Primary
  target   = "aks-prod-eastus2.eastus2.cloudapp.azure.com"
}

resource "azurerm_traffic_manager_azure_endpoint" "dr" {
  name     = "westus2-dr"
  priority = 2  # DR — receives traffic only if primary fails health probes
  target   = "aks-dr-westus2.westus2.cloudapp.azure.com"
}
```

## Failover Runbook

### Step 1: Detect Failure

1. Alert fires: `TrafficManagerEndpointUnhealthy`
2. Verify: Check primary cluster health, node status, and pod health
3. Escalate: If confirmed, proceed to Step 2

### Step 2: Promote DR Cluster

```bash
# 1. Update Traffic Manager priority (via Terraform or portal)
#    Set West US 2 endpoint priority to 1, East US 2 to 2

# 2. Scale DR AKS to production node count
az aks scale \
  --name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --node-count 5

# 3. Wait for Cluster Autoscaler to stabilize (5-10 min)
kubectl --kubeconfig=dr-kubeconfig get nodes -w

# 4. Verify all system pods are Running
kubectl --kubeconfig=dr-kubeconfig get pods -A
```

### Step 3: Restore from Backup

```bash
# Restore latest Velero backup to DR cluster
velero restore create --from-backup daily-backup-20250115 \
  --namespace-mappings app:app

# Verify workloads are running
kubectl --kubeconfig=dr-kubeconfig get pods -A
```

### Step 4: Update DNS and Validate

```bash
# Traffic Manager handles DNS automatically via priority routing
# Verify traffic is flowing to DR region
curl -I https://aks-prod.example.com/healthz  # Should resolve to West US 2

# Run smoke tests against DR cluster
./scripts/smoke-test.sh -c ./dr-kubeconfig -n app
```

### Step 5: Communicate

- Notify stakeholders via runbook escalation chain
- Update status page
- Begin root cause analysis on primary region

## Failback Runbook

Once the primary region is restored:

1. **Snapshot** DR state: Take a fresh Velero backup before failback
2. **Scale down** DR cluster to minimum nodes (cost optimization)
3. **Restore** DR cluster state to primary cluster (if needed for data consistency)
4. **Promote** primary: Set Traffic Manager priority back to 1 for East US 2
5. **Verify** traffic flows to primary region
6. **Keep** DR cluster running at minimum scale for future protection

## Key Terraform Resources

| Resource | Module | Purpose |
|----------|--------|---------|
| `azurerm_traffic_manager_profile` | `trafficmanager` | Geo-routing profile with health probes |
| `azurerm_traffic_manager_azure_endpoint` | `trafficmanager` | Primary and DR endpoints with priority routing |
| `azurerm_storage_account` (GRS) | `backup` | Velero backup storage with geo-redundancy |
| `azurerm_container_registry` (Premium + geo-repl) | `acr` | Container images replicated across regions |

## Backup Strategy

| Backup Type | Schedule | Retention | Storage |
|-------------|----------|-----------|---------|
| Velero (cluster state + PVs) | Every 6 hours | 30 days | GRS Blob Storage |
| Azure SQL (if applicable) | Continuous (auto-backup) | 35 days | Geo-redundant |
| ACR images | Auto-replicated (Premium SKU) | 30 days (cleanup policy) | Geo-replicated |
| Key Vault secrets | Purge-protected | Never auto-deleted | Geo-redundant |

## Testing DR

DR readiness is tested quarterly:

1. **Tabletop exercise** — Walk through failover runbook with SRE team
2. **Partial failover** — Scale DR cluster to production, run traffic for 1 hour, scale back
3. **Full failover** — Annual test: actual Traffic Manager cutover to DR, validate all services

## Multi-Region ADR

See [ADR-023: Multi-Region DR Architecture with Traffic Manager](docs/decisions/adr-023-multi-region-dr.md) for the full rationale.
