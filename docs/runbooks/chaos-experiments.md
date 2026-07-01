# Chaos Experiments Runbook

This runbook documents the chaos experiments available for validating cluster resilience, along with step-by-step procedures for executing, observing, and documenting each experiment.

## Pre-Requisites

```bash
# Install Chaos Mesh
helm repo add chaos-mesh https://charts.chaos-mesh.org
helm install chaos-mesh chaos-mesh/chaos-mesh \
  --namespace chaos-testing \
  --create-namespace \
  --set chaosDaemon.runtime=containerd \
  --set dashboard.create=true

# Verify installation
kubectl get pods -n chaos-testing
kubectl get crds | grep chaos-mesh

# Port-forward dashboard (optional)
kubectl port-forward -n chaos-testing svc/chaos-dashboard 2333:2333
```

## Experiment 1: Pod Kill

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **Duration** | 10 minutes |
| **Impact** | Medium — temporary pod unavailability |
| **What it Proves** | HPA scales up, PDB maintains min available, service continues |

### Procedure

```bash
# 1. Deploy test application (if not already running)
kubectl apply -f gitops/clusters/production/applications/base/
kubectl scale deployment aks-app -n app --replicas=5

# 2. Verify baseline
kubectl get pods -n app
kubectl get hpa -n app

# 3. Start chaos experiment
kubectl apply -f - <<EOF
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-kill-test
  namespace: chaos-testing
spec:
  action: pod-kill
  mode: fixed-percent
  value: "50"
  duration: "10m"
  selector:
    namespaces:
      - app
    labelSelectors:
      app: aks-app
EOF

# 4. Observe (terminal 1)
watch kubectl get pods -n app

# 5. Observe HPA scaling (terminal 2)
watch kubectl get hpa -n app

# 6. Check alerts fired
kubectl port-forward -n monitoring svc/alertmanager 9093:9093 &
# Visit http://localhost:9093
```

### Expected Results

| Check | Expected |
|-------|----------|
| Pods restarted | 50% of 5 = 2-3 pods killed and restarted |
| HPA response | Replicas increase from 5 to 8 within 2 minutes |
| Service continuity | No 5xx errors during pod restarts |
| PDB compliance | Min available pods maintained throughout |

### Cleanup

```bash
kubectl delete podchaos pod-kill-test -n chaos-testing
```

---

## Experiment 2: Network Latency

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **Duration** | 5 minutes |
| **Impact** | Medium — increased request latency |
| **What it Proves** | Retries activate, circuit breaker triggers, timeouts handled gracefully |

### Procedure

```bash
kubectl apply -f - <<EOF
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: network-latency-test
  namespace: chaos-testing
spec:
  action: delay
  mode: all
  selector:
    namespaces:
      - app
  delay:
    latency: "500ms"
  duration: "5m"
  direction: to
EOF
```

### Expected Results

| Check | Expected |
|-------|----------|
| P99 latency | Increases to ~500ms+ |
| Error rate | No errors (retries compensate) |
| Circuit breaker | Opens if latency exceeds 500ms threshold |
| Recovery | Network normalizes within 30s of chaos stop |

---

## Experiment 3: Node Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh + Azure Chaos Studio |
| **Duration** | 15 minutes |
| **Impact** | High — node becomes unreachable |
| **What it Proves** | Cluster Autoscaler replaces node, pods reschedule, workload continues |

### Procedure

```bash
# 1. Identify target node
TARGET_NODE=$(kubectl get nodes -o name | head -1)

# 2. Record current pod distribution
kubectl get pods -A -o wide | grep $TARGET_NODE

# 3. Stop kubelet on target node (via SSH/Bastion)
# ssh azureuser@<node-ip>
# sudo systemctl stop kubelet

# 4. Watch node become NotReady
watch kubectl get nodes

# 5. Cluster Autoscaler provisions replacement
kubectl get events -A --field-selector reason=TriggeredScaleUp

# 6. Verify pods rescheduled to new node
kubectl get pods -A -o wide | grep $TARGET_NODE  # Should be empty
```

### Expected Results

| Check | Expected |
|-------|----------|
| Node status | NotReady within 2 minutes |
| Pod eviction | Pods on failed node enter Terminating |
| New node provisioned | New Ready node in 3-5 minutes |
| Pod rescheduling | All pods Running on new node |
| Workload continuity | Zero customer-visible errors |

---

## Experiment 4: Zone Failure

| Attribute | Value |
|-----------|-------|
| **Tool** | Azure Chaos Studio |
| **Duration** | 20 minutes |
| **Impact** | High — entire availability zone impacted |
| **What it Proves** | Topology Spread Constraints redistribute pods, workload survives |

### Procedure

```bash
# 1. Verify topology spread constraints
kubectl get deployment aks-app -n app -o jsonpath='{.spec.template.spec.topologySpreadConstraints}'

# 2. Verify current pod distribution across zones
kubectl get pods -n app -o wide | awk '{print $7}' | sort | uniq -c

# 3. Use Azure Chaos Studio to disable zone
# Via Azure Portal: Chaos Studio → Targets → Select AKS → Create Experiment
# Experiment: "Shutdown zone" targeting the VNet subnet in specific zone

# 4. Watch pods redistribute
watch kubectl get pods -n app -o wide
```

### Expected Results

| Check | Expected |
|-------|----------|
| Pods in failed zone | Evicted and rescheduled to healthy zones |
| Service availability | No downtime (PDB ensures min available) |
| Autoscaler | Adds nodes in healthy zones if needed |
| Topology balance | Pods evenly distributed across remaining zones |

---

## Experiment 5: CPU Stress

| Attribute | Value |
|-----------|-------|
| **Tool** | Chaos Mesh |
| **Duration** | 3 minutes |
| **Impact** | Medium — increased CPU load |
| **What it Proves** | HPA triggers scaling, system remains stable under pressure |

### Procedure

```bash
kubectl apply -f - <<EOF
apiVersion: chaos-mesh.org/v1alpha1
kind: StressChaos
metadata:
  name: cpu-stress-test
  namespace: chaos-testing
spec:
  mode: one
  selector:
    namespaces:
      - app
    labelSelectors:
      app: aks-app
  stressors:
    cpu:
      workers: 2
      load: 80
  duration: "3m"
EOF
```

### Expected Results

| Check | Expected |
|-------|----------|
| CPU usage | Spikes to 80% on target pods |
| HPA response | Scales from N to N+ replicas within 2 minutes |
| System stability | No OOM kills, no node pressure alarms |
| Post-chaos | CPU normalizes, HPA scales back down |

---

## Safety Guidelines

| Rule | Rationale |
|------|-----------|
| **Never run chaos on production without approval** | Chaos introduces real instability |
| **Always set a duration** | Experiments auto-stop after the specified time |
| **Monitor alerts during experiments** | Ensure expected alerts fire and no unexpected ones |
| **Keep experiments isolated** | Use dedicated `chaos-testing` namespace |
| **Document every experiment** | Record results, observations, and follow-up actions |
| **Have rollback ready** | Know how to stop all chaos in < 30 seconds |

## Emergency Stop

```bash
# Stop ALL chaos experiments immediately
kubectl delete chaosexperiments --all -n chaos-testing
kubectl delete podchaos,networkchaos,stresschaos --all -n chaos-testing

# Verify cluster health
kubectl get pods -A
kubectl get nodes
./scripts/smoke-test.sh -c ./kubeconfig -n app
```

## Chaos Engineering ADR

See [ADR-021: Why Chaos Mesh + Azure Chaos Studio](docs/decisions/adr-021-chaos-engineering.md) for the full rationale.
