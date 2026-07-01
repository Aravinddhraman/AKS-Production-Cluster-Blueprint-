# Staging Environment Setup

## Overview

The staging GitOps environment mirrors production with reduced resource allocations for cost optimization while maintaining all security and observability patterns.

## Key Differences from Production

| Aspect | Production | Staging |
|--------|-----------|---------|
| Replicas | 3+ | 1-2 |
| CPU requests | 100m | 50m |
| CPU limits | 500m | 250m |
| Memory requests | 128Mi | 64Mi |
| Memory limits | 256Mi | 128Mi |
| Max HPA replicas | 5 | 3 |
| Node pools | 3 (system, user, spot) | 1-2 |

## File Structure

```
gitops/clusters/staging/
├── applications/
│   ├── base/              # Shared Kubernetes manifests
│   ├── kustomization.yaml # Staging applications overlay
│   └── overlays/
│       └── staging/       # Staging-specific patches
├── flux-system/           # Flux configuration
├── helm/                  # Helm releases (monitoring, ingress, etc.)
├── gotk-sync.yaml        # Flux GitRepository and Kustomization
├── kustomization.yaml    # Cluster-level kustomization
└── README.md             # Staging cluster documentation
```

## Deployment Steps

### 1. Bootstrap Staging Cluster

```bash
# Create Azure resources (follow terraform/environments/staging setup)
cd terraform/environments/staging
terraform plan -var-file="terraform.tfvars"
terraform apply
```

### 2. Install Flux

```bash
# Bootstrap Flux in staging cluster
flux bootstrap github \
  --owner=your-org \
  --repo=your-repo \
  --path=gitops/clusters/staging \
  --personal
```

### 3. Verify GitOps

```bash
# Check Flux status
flux get all --all-namespaces

# Verify staging applications
kubectl get pods -n app
kubectl logs -n app -l app=aks-webapp --tail=50
```

## Monitoring Staging Deployment

### Check GitRepository Sync

```bash
kubectl -n flux-system describe gitrepository flux-system
kubectl -n flux-system logs deployment/source-controller --tail=50
```

### Check Kustomization Status

```bash
kubectl -n flux-system describe kustomization flux-system
kubectl -n flux-system logs deployment/kustomize-controller --tail=50
```

### Verify Application Status

```bash
# Check app deployment status
kubectl -n app get deployment
kubectl -n app describe deployment aks-webapp
kubectl -n app logs deployment/aks-webapp --tail=50
```

## Scaling Staging Cluster

To temporarily scale up for testing:

```bash
# Patch replicas
kubectl -n app patch deployment aks-webapp --type='json' \
  -p='[{"op": "replace", "path": "/spec/replicas", "value":3}]'

# This will be reverted by Flux on next sync (1m default)
# To make it persistent, update: gitops/clusters/staging/applications/overlays/staging/app-values-patch.yaml
```

## Troubleshooting

### Application Won't Deploy

```bash
# 1. Check Flux logs
kubectl -n flux-system logs -f deployment/kustomize-controller

# 2. Check image pull errors
kubectl -n app describe pod <pod-name>

# 3. Check resource constraints
kubectl describe node
kubectl top nodes
kubectl top pods -n app
```

### DNS/Networking Issues

```bash
# Test DNS from pod
kubectl -n app exec -it <pod-name> -- nslookup kubernetes.default

# Check ingress
kubectl -n app get ingress
kubectl -n app describe ingress aks-webapp
```

## Production Promotion

When staging tests pass, promote to production:

1. **Tag release**: `git tag v1.0.0`
2. **Update production** gitops/clusters/production with tested values
3. **Push**: `git push origin main --tags`
4. **Verify**: Check Flux sync on production cluster

```bash
# Monitor production sync
kubectl -n flux-system logs -f deployment/kustomize-controller
```

## See Also

- [Production Setup](./PRODUCTION_SETUP.md)
- [GitOps Workflow](./GITOPS_WORKFLOW.md)
- [Flux Documentation](https://fluxcd.io/docs/)
