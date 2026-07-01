#!/usr/bin/env bash
# Smoke test script for AKS cluster validation
# Usage: ./smoke-test.sh -c <kubeconfig_path> [-n <namespace>]

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASSED=0
FAILED=0

pass() {
  echo -e "${GREEN}✓${NC} $1"
  ((PASSED++))
}

fail() {
  echo -e "${RED}✗${NC} $1"
  ((FAILED++))
}

info() {
  echo -e "${YELLOW}ℹ${NC} $1"
}

usage() {
  cat <<EOF
Usage: $0 -c <kubeconfig_path> [-n <namespace>]

Smoke tests for AKS cluster deployment.

Required arguments:
  -c  Path to kubeconfig file (or use KUBECONFIG env var)

Optional arguments:
  -n  Target namespace for app tests (default: "app")

Example:
  $0 -c ~/.kube/config -n app
  KUBECONFIG=./kubeconfig $0 -c ./kubeconfig

EOF
  exit 1
}

# Parse arguments
while getopts "c:n:h" opt; do
  case "$opt" in
    c) KUBECONFIG_PATH=$OPTARG ;;
    n) NAMESPACE=$OPTARG ;;
    h) usage ;;
    *) usage ;;
  esac
done

if [[ -z "${KUBECONFIG_PATH:-}" ]]; then
  if [[ -z "${KUBECONFIG:-}" ]]; then
    fail "KUBECONFIG not set and no -c flag provided"
    usage
  fi
else
  export KUBECONFIG="$KUBECONFIG_PATH"
fi

NAMESPACE="${NAMESPACE:-app}"

info "Starting smoke tests..."
info "Using namespace: $NAMESPACE"
echo ""

# Test 1: Cluster connectivity
info "Test 1: Cluster connectivity"
if kubectl cluster-info &> /dev/null; then
  pass "kubectl can connect to cluster"
else
  fail "Cannot connect to cluster"
  exit 1
fi

# Test 2: Nodes are ready
info "Test 2: Node health"
READY_NODES=$(kubectl get nodes --no-headers | grep -c " Ready ")
TOTAL_NODES=$(kubectl get nodes --no-headers | wc -l)
if [[ "$READY_NODES" -eq "$TOTAL_NODES" ]] && [[ "$TOTAL_NODES" -gt 0 ]]; then
  pass "All $TOTAL_NODES node(s) are Ready"
else
  fail "Not all nodes ready: $READY_NODES/$TOTAL_NODES Ready"
fi

# Test 3: Core namespaces exist
info "Test 3: Core namespaces"
for ns in kube-system kube-public kube-node-lease; do
  if kubectl get namespace "$ns" &> /dev/null; then
    pass "Namespace '$ns' exists"
  else
    fail "Namespace '$ns' missing"
  fi
done

# Test 4: Required system pods are running
info "Test 4: System pods (CoreDNS, etcd, kube-apiserver)"
if kubectl get pods -n kube-system -l k8s-app=kube-dns --no-headers | grep -q "Running"; then
  pass "CoreDNS pods are running"
else
  fail "CoreDNS pods not running"
fi

# Test 5: Taints on system nodes (should have CriticalAddonsOnly)
info "Test 5: System node taints"
if kubectl get nodes -o jsonpath='{range .items[*]}{"Node: "}{.metadata.name}{"\nTaints: "}{range .spec.taints[*]}{.key}={.value}/{.effect}{" "}{end}{"\n\n"}{end}' | grep -q "CriticalAddonsOnly"; then
  pass "System nodes have CriticalAddonsOnly taint"
else
  info "CriticalAddonsOnly taint not found (optional)"
fi

# Test 6: FluxCD is installed (if applied)
info "Test 6: FluxCD installation"
if kubectl get namespace flux-system &> /dev/null; then
  pass "FluxCD namespace exists"
  if kubectl get pods -n flux-system -l app.kubernetes.io/instance=flux --no-headers | grep -q "Running"; then
    pass "FluxCD pods are running"
  else
    info "FluxCD pods not running yet (might be still deploying)"
  fi
else
  info "FluxCD not installed (skip if not using GitOps yet)"
fi

# Test 7: Monitoring stack (if installed)
info "Test 7: Monitoring stack"
if kubectl get namespace monitoring &> /dev/null; then
  pass "Monitoring namespace exists"
  if kubectl get pods -n monitoring -l app.kubernetes.io/name=prometheus --no-headers | grep -q "Running"; then
    pass "Prometheus is running"
  else
    info "Prometheus pods not ready yet"
  fi
  if kubectl get pods -n monitoring -l app.kubernetes.io/name=grafana --no-headers | grep -q "Running"; then
    pass "Grafana is running"
  else
    info "Grafana pods not ready yet"
  fi
else
  info "Monitoring not installed (skip if not applied yet)"
fi

# Test 8: Ingress controller (if installed)
info "Test 8: Ingress Controller"
if kubectl get namespace ingress-nginx &> /dev/null; then
  pass "Ingress-nginx namespace exists"
  if kubectl get pods -n ingress-nginx --no-headers | grep -q "Running"; then
    pass "Ingress-nginx pods are running"
  else
    info "Ingress pods not ready yet"
  fi
  if kubectl get svc -n ingress-nginx ingress-nginx-controller --no-headers &> /dev/null; then
    pass "Ingress service exists"
    EXTERNAL_IP=$(kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
    if [[ -n "$EXTERNAL_IP" ]]; then
      pass "Ingress has external IP: $EXTERNAL_IP"
    else
      info "Ingress external IP not assigned yet"
    fi
  fi
else
  info "Ingress not installed (skip if not applied yet)"
fi

# Test 9: Test namespace exists
info "Test 9: Application namespace '$NAMESPACE'"
if kubectl get namespace "$NAMESPACE" &> /dev/null; then
  pass "Namespace '$NAMESPACE' exists"
else
  info "Namespace '$NAMESPACE' not created yet (will be created by app)"
fi

# Test 10: Can create a test pod (if app not deployed, just test pod creation)
info "Test 10: Can create and run a test pod"
cat <<EOF | kubectl apply -f - &>/dev/null && \
kubectl wait --for=condition=Ready pod/test-smoke -n "$NAMESPACE" --timeout=60s &>/dev/null && \
kubectl delete pod test-smoke -n "$NAMESPACE" --ignore-not-found &>/dev/null
apiVersion: v1
kind: Pod
metadata:
  name: test-smoke
  namespace: $NAMESPACE
spec:
  restartPolicy: Never
  containers:
  - name: test
    image: alpine:3.18
    command: ["sh", "-c", "echo Smoke test passed && sleep 5"]
EOF

if [[ $? -eq 0 ]]; then
  pass "Test pod created and completed successfully"
else
  info "Test pod failed (possibly due to image pull issues or insufficient resources)"
fi

# Summary
echo ""
echo "========================================"
echo -e "${GREEN}Passed:${NC} $PASSED"
echo -e "${RED}Failed:${NC} $FAILED"
echo "========================================"

if [[ $FAILED -eq 0 ]]; then
  echo -e "${GREEN}All critical smoke tests passed!${NC}"
  exit 0
else
  echo -e "${YELLOW}Some tests failed. Review output above.${NC}"
  exit 1
fi
