# Disaster Recovery Runbook

## Overview

This runbook provides step-by-step procedures for recovering from infrastructure failures. Target RPO: < 1 hour. Target RTO: < 2 hours for full cluster failure.

## Pre-requisites

| Item | Value |
|------|-------|
| Terraform state | Azure Storage account (geo-redundant) |
| Backup storage | Azure Blob Storage (separate from state) |
| Backup tool | Velero |
| Backup frequency | Every 6 hours |
| DNS provider | Azure DNS (managed by ExternalDNS) |
| GitOps repo | GitHub (can restore FluxCD) |
| Jumpbox | Bastion host with admin access |

## Backup Strategy

### What Gets Backed Up (Velero)

| Resource | Frequency | Retention |
|----------|-----------|-----------|
| All namespaces | Every 6 hours | 30 days |
| Persistent Volumes | Every 6 hours | 30 days |
| Secrets | Every 6 hours | 30 days |
| ConfigMaps | Every 6 hours | 30 days |
| CRDs | Every backup | 30 days |

### Backup Storage Location

```hcl
# terraform/modules/backup/main.tf
resource "azurerm_storage_account" "velero" {
  name                     = "${var.name}velero"
  resource_group_name      = var.resource_group_name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "GRS"  # Geo-redundant
  allow_blob_public_access = false
  min_tls_version          = "TLS1_2"
  enable_https_traffic_only = true

  network_rules {
    default_action             = "Deny"
    virtual_network_subnet_ids = [module.networking.private_endpoints_subnet_id]
    private_link_access {
      endpoint_resource_id = azurerm_kubernetes_cluster.main.id
    }
  }
}
```

## Scenario 1: Failed Node Recovery

**Detection:** Prometheus alert `NodeNotReady` fires. Node in `NotReady` state for > 2 minutes.

**Steps:**

1. Verify node status:
   ```bash
   kubectl get nodes
   kubectl describe node <node-name>
   ```

2. Check if Karpenter/Cluster Autoscaler is already handling:
   ```bash
   # Wait 5 minutes for autoscaler to provision replacement
   kubectl get nodes -w
   ```

3. If no replacement node appears after 5 minutes:
   ```bash
   # Manual node drain
   kubectl drain <node-name> --force --delete-emptydir-data --ignore-daemonsets

   # Delete the node
   kubectl delete node <node-name>

   # Trigger cluster autoscaler re-evaluation
   kubectl get events --field-selector reason=TriggeredScaleUp
   ```

4. Verify pods rescheduled:
   ```bash
   kubectl get pods -A -o wide | grep <old-node-name>
   # Should show 0 pods on the deleted node
   kubectl get pods -A -w  # Watch new pods come up
   ```

**Expected RTO:** < 5 minutes (autoscaler handles automatically)

## Scenario 2: Zone-Level Outage

**Detection:** Multiple nodes in one AZ go `NotReady`. Alerts fire across deployments.

**Steps:**

1. Verify the AZ is affected:
   ```bash
   kubectl get nodes -l topology.kubernetes.io/zone=<zone-name> -o wide
   ```

2. Confirm zone disruption:
   ```bash
   # Check Azure status
   curl -s https://status.azure.com/ | grep <region>
   ```

3. **No manual intervention required** if:
   - Node pools have `availability_zones = [1, 2, 3]`
   - Pod Disruption Budgets enforce `minAvailable`
   - Topology Spread Constraints distribute pods across zones

   Pods automatically reschedule to healthy zones.

4. Verify PDB status:
   ```bash
   kubectl get pdb -A
   ```

5. Review Topology Spread Constraints:
   ```bash
   kubectl describe deployment <app-name> -n <namespace>
   # Should show topologySpreadConstraints in pod template
   ```

**Expected RTO:** 0 (self-healing via multi-AZ deployment)

## Scenario 3: Full Cluster Failure

**Detection:**
- Cannot reach API server (private endpoint)
- FluxCD sync fails with connection errors
- All workloads down

**Recovery Steps:**

```mermaid
graph TD
    START[Cluster Failure Detected]
    ASSESS{Assess Scope}
    PLANTS[Plan Terraform<br/>Infrastructure]
    TF_APPLY[terraform apply<br/>New AKS Cluster]
    INSTALL[Install FluxCD<br/>reconnect to GitOps repo]
    VELERO_RESTORE[velero restore create<br/>--from-backup <latest>]
    WAIT[Wait for all workloads]
    VALIDATE[Smoke Tests]
    DNS_SWITCH[Switch Traffic<br/>via Front Door]
    DONE[Recovery Complete]

    START --> ASSESS
    ASSESS --> PLANTS
    PLANTS --> TF_APPLY
    TF_APPLY --> INSTALL
    INSTALL --> VELERO_RESTORE
    VELERO_RESTORE --> WAIT
    WAIT --> VALIDATE
    VALIDATE --> DNS_SWITCH
    DNS_SWITCH --> DONE

    style START fill:#fce4ec
    style DONE fill:#e8f5e8
```

### 1. Plan New Infrastructure

```bash
cd terraform/environments/prod
terraform plan -out=dr-recovery.tfplan
# Review plan — no changes expected if using same resource names
terraform apply dr-recovery.tfplan
```

**Note:** Terraform state in Azure Storage (GRS) preserves resource names. A new cluster gets the same name/identity → FluxCD reconnects automatically.

### 2. Bootstrap FluxCD

```bash
# Get kubeconfig from new cluster
terraform output kube_config > ~/.kube/config-dr

# Bootstrap FluxCD
flux bootstrap github \
  --owner=<org> \
  --repository=gitops \
  --branch=main \
  --path=clusters/production \
  --kubeconfig=~/.kube/config-dr
```

### 3. Restore from Velero Backup

```bash
# Install velero CLI
velero install --provider azure --bucket <velero-storage> \
  --secret-file ./credentials-velero

# List available backups
velero backup get

# Restore latest backup
velero restore create --from-backup <latest-backup-name> \
  --wait --timeout 30m

# Monitor restore progress
velero restore describe <restore-name>
velero restore logs <restore-name>
```

### 4. Validate Services

```bash
# Check all pods are running
kubectl get pods -A
kubectl wait --for=condition=Ready pod --all -A --timeout=300s

# Verify ingress
kubectl get ingress -A
# Check external IP assigned

# Smoke test
curl -s -o /dev/null -w "%{http_code}" https://app.contoso.com/health
# Expect: 200

# Verify Velero restores
kubectl get pv -A  # Persistent volumes should be restored
kubectl get secrets -A  # Secrets from Key Vault sync via ESO
```

### 5. Restore DNS

ExternalDNS automatically creates records when Ingress resources are restored. Verify:

```bash
# Check DNS resolution
nslookup app.contoso.com

# Check Front Door routing
az webapp show --name <front-door-name> --resource-group <rg> \
  --query "properties.{backendPool: backendPools}"
```

**Expected RTO:** < 2 hours from detection to full recovery

## Scenario 4:accidental Resource Deletion

**Detection:** Resource deleted via portal/CLI. Terraform state still has it.

**Recovery:**

1. If Terraform still has state: `terraform apply` recreates it
2. If state was also deleted: restore from GRS backup
   ```bash
   # Download latest state backup
   az storage blob download \
     --container-name tfstate \
     --name prod/terraform.tfstate \
     --file ./recovered-state.tfstate \
     --account-name <storage-account>
   ```
3. Import recovered state back into Terraform

**Prevention:** `purge_protection_enabled = true` on Key Vault. GRS on state storage.

## Scenario 5: Key Vault Secret Compromise

**Detection:** Secret leaked, exposed in logs, or compromised credential.

**Recovery:**

1. **Immediate:**
   ```bash
   # Rotate the compromised secret in Key Vault
   az keyvault secret set --vault-name <kv-name> --name <secret-name> --value <new-value>
   ```

2. **Key Vault auto-rotation** handles the rest:
   - ESO detects the new version within its polling interval (default 1 hour)
   - K8s Secret is updated atomically
   - Pods pick up new secret on next reconcile (no restart needed for volume mounts)

3. **Audit:**
   ```bash
   # Check Key Vault access logs
   az monitor log-analytics query \
     --workspace <log-analytics-workspace> \
     --analytics-query "AzureDiagnostics | where Category == 'AuditEvent'"
   ```

## Certificates

### cert-manager Certificate Renewal

**Automatic:** cert-manager auto-renews certificates 30 days before expiry. The `Certificate` resource handles this without manual intervention.

**Manual renewal (if needed):**

```bash
kubectl certificate renew <certificate-name> -n <namespace>
kubectl describe certificate <certificate-name> -n <namespace>
# Watch for "Ready" condition
# Takes 1-2 minutes for Let's Encrypt validation
```

**Alert threshold:** Prometheus alert fires at 7 days before expiry.

## On-Call Escalation

| Severity | Response Time | Escalation |
|----------|--------------|------------|
| P1 (Cluster down) | 15 minutes | On-call SRE → Platform Lead |
| P2 (Major service degradation) | 30 minutes | On-call SRE |
| P3 (Minor issue) | 4 hours | Next business day |

---

# Incident Response Runbook

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|---------|
| **P1 — Critical** | Full service outage or data loss | Cluster unreachable, database corruption |
| **P2 — Major** | Significant degradation, workaround exists | High error rate, slow responses |
| **P3 — Minor** | Limited impact, no workaround needed | Single pod crash, misconfiguration |

## Incident Response Process

```
1. DETECT     Prometheus alerts, on-call page, user report
     │
2. ASSESS     Triage in Slack #incidents channel
     │            Assign Incident Commander
     │            Determine severity
     ▼
3. MITIGATE   Reduce blast radius
     │            Scale up/out, disable features, redirect traffic
     ▼
4. RESOLVE    Fix root cause
     │            Deploy fix, verify recovery
     ▼
5. POST-MORTEM  Within 48 hours
                Root cause analysis
                Action items with owners
                Update runbooks
```

## Evidence

- `Azure/terraform/modules/backup/` — Velero + Blob Storage module scaffolded
- `Azure/monitoring/alertmanager/` — Alert rules directory scaffolded
- `Azure/docs/monitoring.md` — Full monitoring stack documentation
- All runbook procedures reference actual scaffolding in the repo
