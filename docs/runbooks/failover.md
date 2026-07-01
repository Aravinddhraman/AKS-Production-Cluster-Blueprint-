# Failover Runbook

This runbook provides step-by-step procedures for failing over from the primary region (East US 2) to the DR region (West US 2), and for failback after recovery.

## Pre-requisites

- DR AKS cluster already provisioned in West US 2 (minimal scale: 1-3 nodes)
- ACR Premium with geo-replication enabled
- Traffic Manager profile configured with priority-based routing
- DR cluster kubeconfig stored in Key Vault
- Runbook access: PagerDuty on-call, Teams incident channel

## Failover: Primary → DR

### Step 1: Declare Incident

1. Open incident in incident management system
2. Assign incident commander and SRE lead
3. Create Teams channel: `#incident-<date>-dr-failover`
4. Start incident timer (RTO clock starts)

### Step 2: Verify Primary Failure

```bash
# Check primary cluster health
kubectl --kubeconfig=primary-kubeconfig get nodes
kubectl --kubeconfig=primary-kubeconfig get pods -A

# Check AKS control plane
az aks show --name aks-prod-eastus2 --resource-group contoso-workload-rg \
  --query "provisioningState"

# Check if region-level outage
az provider show --namespace Microsoft.Compute --query \
  "resourceTypes[?resourceType=='availabilitySets'].locations"
```

**Decision gate:** If primary is confirmed unrecoverable within 30 minutes, proceed to Step 3.

### Step 3: Update Traffic Manager Priority

```bash
# Option A: Via Terraform (recommended — infrastructure as code)
cd terraform/environments/prod
terraform plan -var-file=terraform.tfvars -out=tfplan
# Update priority: West US 2 = 1, East US 2 = 2
terraform apply tfplan

# Option B: Via Azure CLI (emergency)
az network traffic-manager endpoint update \
  --name eastus2-primary \
  --profile-name contoso-tm-prod \
  --resource-group contoso-network-rg \
  --priority 2

az network traffic-manager endpoint update \
  --name westus2-dr \
  --profile-name contoso-tm-prod \
  --resource-group contoso-network-rg \
  --priority 1
```

Verify DNS propagation:
```bash
nslookup aks-prod.contoso.com
# Should resolve to West US 2 IP
```

### Step 4: Scale DR Cluster to Production

```bash
# Scale system node pool
az aks nodepool scale \
  --name systempool \
  --cluster-name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --node-count 3

# Scale user node pool
az aks nodepool scale \
  --name userpool \
  --cluster-name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --node-count 5

# Monitor scaling
az aks nodepool list \
  --cluster-name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --query "[].{name:name, count:count}"
```

### Step 5: Restore from Backup

```bash
# Get DR cluster credentials
az aks get-credentials \
  --name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --file dr-kubeconfig

# List available backups
velero --kubeconfig=dr-kubeconfig backup get

# Restore most recent backup
velero --kubeconfig=dr-kubeconfig restore create \
  --from-backup daily-backup-$(date +%Y%m%d) \
  --namespace-mappings app:app \
  --wait

# Verify restored resources
kubectl --kubeconfig=dr-kubeconfig get pods -A
kubectl --kubeconfig=dr-kubeconfig get pvc -A
```

### Step 6: Validate DR Environment

```bash
# Run smoke tests
./scripts/smoke-test.sh -c ./dr-kubeconfig -n app

# Verify FluxCD is synced
flux --kubeconfig=dr-kubeconfig get all -A

# Verify ingress is healthy
kubectl --kubeconfig=dr-kubeconfig get ingress -A

# Verify external access
curl -I https://aks-prod.contoso.com/healthz

# Verify monitoring
kubectl --kubeconfig=dr-kubeconfig port-forward \
  svc/prometheus-grafana -n monitoring 3000:80
```

### Step 7: Communicate and Monitor

1. Update status page: "Service degraded; traffic routed to West US 2"
2. Notify stakeholders via email/Teams
3. Set up enhanced monitoring for DR cluster (alert every 15 min on health)
4. Begin root-cause analysis on primary region

## Failback: DR → Primary

### Step 1: Confirm Primary Recovery

```bash
# Verify primary cluster is healthy
az aks show --name aks-prod-eastus2 --resource-group contoso-workload-rg \
  --query "provisioningState"

kubectl --kubeconfig=primary-kubeconfig get nodes
kubectl --kubeconfig=primary-kubeconfig get pods -A
```

### Step 2: Snapshot DR State

```bash
# Take fresh backup before failback
velero --kubeconfig=dr-kubeconfig backup create \
  --include-namespaces app \
  --ttl 720h0m0s \
  pre-failback-backup
```

### Step 3: Restore to Primary

```bash
# Restore latest backup to primary cluster
velero --kubeconfig=primary-kubeconfig restore create \
  --from-backup pre-failback-backup \
  --namespace-mappings app:app \
  --wait
```

### Step 4: Update Traffic Manager Priority

```bash
# Promote primary back to priority 1
az network traffic-manager endpoint update \
  --name eastus2-primary \
  --profile-name contoso-tm-prod \
  --resource-group contoso-network-rg \
  --priority 1

az network traffic-manager endpoint update \
  --name westus2-dr \
  --profile-name contoso-tm-prod \
  --resource-group contoso-network-rg \
  --priority 2
```

### Step 5: Scale Down DR

```bash
# Scale DR back to minimum
az aks nodepool scale \
  --name userpool \
  --cluster-name aks-dr-westus2 \
  --resource-group contoso-workload-rg \
  --node-count 1
```

### Step 6: Validate All Systems

```bash
# Run smoke tests on primary
./scripts/smoke-test.sh -c ./primary-kubeconfig -n app

# Verify traffic routing
curl -I https://aks-prod.contoso.com/healthz

# Close incident
```

## Recovery Time Objectives

| Step | Estimated Duration | Cumulative (RTO) |
|------|-------------------|-----------------|
| Declare incident + verify failure | 15 min | 15 min |
| Update Traffic Manager | 5 min | 20 min |
| Scale DR cluster | 15 min | 35 min |
| Restore from Velero backup | 30 min | 65 min |
| Validate + smoke tests | 30 min | 95 min |
| **Total (within SLA)** | | **< 2 hours** |

## Recovery Point Objective

- Velero backups every 6 hours
- GRS storage replication lag: < 15 minutes
- **RPO: < 6 hours** (max data loss = backups taken since last 6-hour window)

## Escalation Contacts

| Role | Contact | Escalation Path |
|------|---------|----------------|
| SRE On-Call | PagerDuty: `aks-platform` | Platform Engineering Manager |
| Azure Support | Support ticket (Severity A) | Microsoft TAM |
| Security | Security team Slack | CISO |
