# Chaos Engineering

Very few portfolio projects include chaos engineering. This one does. Chaos experiments validate that the cluster recovers from realistic failures — proving that Prometheus alerts fire, Cluster Autoscaler replaces nodes, HPA scales pods, and PDBs maintain minimum availability.

## Tools

| Tool | Scope | Purpose |
|------|-------|---------|
| **Azure Chaos Studio** | Azure resource level | Managed chaos for AKS node failures, zone failures, network latency injection |
| **Chaos Mesh** | Kubernetes level | Pod kill, network partition, CPU hog, disk I/O stress, time skew |

## Experiment Library

### Pod Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **What it proves** | HPA detects CPU spike → scales replicas; PDB ensures min available; service continues |
| **Runbook** | Kill 50% of app pods → HPA scales from 5→8 within 2 min → zero customer-visible errors |

```
chaos-mesh pod-kill \
  -n app \
  -l app=aks-app \
  -p 50 \
  --grace-period 30
```

### Node Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Azure Chaos Studio + Chaos Mesh |
| **What it proves** | Cluster Autoscaler replaces node; pods reschedule to healthy nodes; workload continues |
| **Runbook** | Shutdown node ip-10-0-1-42 → new node provisioned in 3 min → pods rescheduled |

### Network Partition

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **What it proves** | Network policies hold; retries with exponential backoff activate; circuit breaker triggers |
| **Runbook** | Block egress from app namespace for 30s → retries exhaust → circuit breaker → degraded mode → network restored → recovery |

### Zone Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Azure Chaos Studio |
| **What it proves** | Topology Spread Constraints redistribute pods; NRP triggers; Cluster Autoscaler adds nodes in healthy zone |
| **Runbook** | Fail zone eastus2-3 → pods in zone 3 get evicted → TSC schedules to zones 1 & 2 → 5 min recovery |

### Disk Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **What it proves** | Velero backup survives; data persists in GRS storage; recovery from backup works |
| **Runbook** | Fill disk to 95% → pod evicted → Velero backup (6h schedule) has valid snapshot → restore test |

### High CPU Stress

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **What it proves** | HPA triggers scaling; requests are maintained; system remains stable under pressure |
| **Runbook** | Inject CPU stress (80% of 2 cores for 60s) → HPA detects → scales from 3→6 → stress stops → pods drain |

## Running Experiments

### Prerequisites

```bash
# Install Chaos Mesh
helm repo add chaos-mesh https://charts.chaos-mesh.org
helm install chaos-mesh chaos-mesh/chaos-mesh \
  --namespace chaos-testing \
  --create-namespace \
  --set chaosDaemon.runtime=containerd

# Verify installation
kubectl get pods -n chaos-testing
kubectl get crds | grep chaos-mesh
```

### Basic Experiment (Pod Kill)

```yaml
# chaos-experiments/pod-kill.yaml
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-kill-app
  namespace: chaos-testing
spec:
  action: pod-kill
  mode: one
  selector:
    namespaces:
      - app
    labelSelectors:
      app: aks-app
  scheduler:
    cron: "@every 5m"
  duration: "30s"
```

Apply and observe:

```bash
kubectl apply -f chaos-experiments/pod-kill.yaml

# Watch the chaos happen
kubectl describe podchaos pod-kill-app -n chaos-testing
kubectl get events -n app --sort-by='.lastTimestamp'
```

### Automated Chaos Pipeline

Chaos experiments can be run automatically as part of CI/CD:

```yaml
# In CI pipeline, after successful deployment to staging:
- name: Run chaos experiments
  run: |
    kubectl apply -f chaos-experiments/
    sleep 300  # Run for 5 minutes
    kubectl delete -f chaos-experiments/

- name: Validate recovery
  run: |
    ./scripts/smoke-test.sh -c ./kubeconfig -n app
```

## Observability During Chaos

| What to Watch | Where |
|---------------|-------|
| HPA scaling events | `kubectl get hpa -w` |
| Pod restart counts | Prometheus → `kube_pod_container_status_restarts_total` |
| Node replacement | `kubectl get nodes -w` (watch for NotReady → new Ready) |
| Alert firing | Alertmanager → verify expected alerts fire |
| Velero backup health | `velero backup get` |

## Chaos Engineering ADR

See [ADR-021: Why Chaos Mesh + Azure Chaos Studio](docs/decisions/adr-021-chaos-engineering.md) for the full rationale.
