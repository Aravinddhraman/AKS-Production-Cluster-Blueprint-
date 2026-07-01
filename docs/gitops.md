# GitOps

## Philosophy

GitOps means the **Git repository is the single source of truth** for the desired cluster state. No `kubectl apply` from CI. Every change goes through Git, and FluxCD continuously reconciles the actual state with the desired state.

```
┌─────────────────────────────────────────────────────────────┐
│                     GitOps Principle                          │
│                                                             │
│  git push → FluxCD detects → applies to cluster             │
│                                                             │
│  Benefits:                                                  │
│  • Fully auditable change history                           │
│  • No credentials in CI (FluxCD has cluster access)         │
│  • Self-healing (drift → auto-correct)                      │
│  • Easy rollback (git revert → FluxCD rolls back)          │
│  • PR-based deployments with review                         │
└─────────────────────────────────────────────────────────────┘
```

## FluxCD Architecture

```mermaid
graph TB
    subgraph "GitOps Repository"
        INFRA[infrastructure/<br/>NGINX, cert-manager,<br/>ESO, monitoring]
        APPS[applications/<br/>base + overlays]
        CLUSTER[clusters/<br/>flux-system config]
    end

    subgraph "FluxCD Controllers (in AKS)"
        SRC[Source Controller<br/>watches Git repos]
        KUST[Kustomize Controller<br/>applies kustomize overlays]
        HELM[Helm Controller<br/>renders Helm charts]
        NOTIF[Notification Controller<br/>alerts on sync status]
        IMG[Image Reflector<br/>auto-updates image tags]
    end

    INFRA --> SRC
    APPS --> SRC
    CLUSTER --> SRC

    SRC --> KUST
    SRC --> HELM
    KUST --> NOTIF
    HELM --> NOTIF

    style INFRA fill:#e8f5e8
    style CLUSTER fill:#fff3e0
    style HELM fill:#e1f5fe
```

## Repository Structure

```
gitops/
├── clusters/
│   ├── production/
│   │   ├── flux-system/
│   │   │   ├── gotk-sync.yaml       # Flux bootstrap config
│   │   │   ├── gotk-values.yaml     # Flux values
│   │   │   └── kustomization.yaml
│   │   └── infrastructure.yaml       # Root kustomize for infra
│   └── staging/
│       └── flux-system/
├── infrastructure/
│   ├── nginx-ingress/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── kustomization.yaml
│   ├── cert-manager/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── kustomization.yaml
│   ├── external-secrets/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── kustomization.yaml
│   ├── monitoring/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── kustomization.yaml
│   └── security/
│       ├── gatekeeper/
│       └── network-policies/
└── applications/
    ├── base/                         # Kustomize base (environment-agnostic)
    │   ├── deployment.yaml
    │   ├── service.yaml
    │   ├── hpa.yaml
    │   ├── pdb.yaml
    │   ├── probes.yaml
    │   └── kustomization.yaml
    ├── overlays/
    │   ├── production/
    │   │   ├── kustomization.yaml
    │   │   ├── replica-patch.yaml    # Scale to 3
    │   │   ├── resources-patch.yaml  # Production resource limits
    │   │   └── ingress-patch.yaml    # Production domain + TLS
    │   └── staging/
    │       ├── kustomization.yaml
    │       ├── replica-patch.yaml    # Scale to 1
    │       └── resources-patch.yaml  # Smaller resources for cost
```

## Bootstrap Process

```bash
# One-time: bootstrap FluxCD onto the AKS cluster
flux bootstrap github \
  --owner=<org> \
  --repository=gitops \
  --branch=main \
  --path=clusters/production \
  --personal=false \
  --token-auth-only
```

This creates:
1. A `flux-system` namespace in AKS
2. SSH key or GitHub App credentials stored as a K8s secret
3. GitRepository and Kustomization resources pointing to the GitOps repo
4. Continuous reconciliation every 1 minute

## Deployment Promotion Flow

```
Development
│
│ Developer pushes to main
│
▼
Staging (GitOps auto-deploys)
│
│ Smoke tests run
│ Manual QA validation
│
▼
Production (manual promotion)
│
│ Create PR: staging overlay → production overlay
│ Adjust: replica count, resource limits, ingress domain
│ Code review + approval
│
▼
Production (GitOps auto-deploys)
│
│ Canary: 5% traffic
│ Validate metrics: error rate, latency, resource usage
│ Progressive: 5% → 20% → 50% → 100%
│
▼  (if failure)
Automatic Rollback
│
│ FluxCD detects failed deployment
│ Reverts to last known good commit
│
```

## Environment Promotion via Kustomize

```yaml
# applications/base/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - deployment.yaml
  - service.yaml
  - hpa.yaml
  - pdb.yaml
namespace: default

commonLabels:
  environment: base

---
# applications/overlays/production/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: production

resources:
  - ../../base

namePrefix: prod-

commonLabels:
  environment: production

replicas:
  - name: my-app
    count: 3

patchesStrategicMerge:
  - replica-patch.yaml
  - resources-patch.yaml
  - ingress-patch.yaml

images:
  - name: myregistry.azurecr.io/my-app
    newTag: v1.2.3
```

## Drift Detection & Self-Healing

FluxCD continuously compares desired state (Git) with actual state (cluster). When drift is detected:

| Scenario | FluxCD Action |
|----------|--------------|
| Manual `kubectl edit` | Reverts to Git state within 1 minute |
| Pod deleted | Recreates from Git manifest |
| ConfigMap/Secret modified | Reverts to Git version |
| Image tag in deployment differs | Reverts to tagged version (if `imagePolicy` is configured) |

```yaml
# clusters/production/flux-system/gotk-sync.yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: flux-system
  namespace: flux-system
spec:
  interval: 1m
  url: ssh://git@github.com/<org>/gitops
  ref:
    branch: main
  secretRef:
    name: ssh-auth

---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: infrastructure
  namespace: flux-system
spec:
  interval: 5m
  path: ./infrastructure
  prune: true              # Delete resources removed from Git
  sourceRef:
    kind: GitRepository
    name: flux-system
  validation: client        # Validate resources before applying
  healthChecks:
    - apiVersion: apps/v1
      kind: Deployment
      name: nginx-ingress
      namespace: nginx-ingress
```

## Image Update Automation

FluxCD's Image Update Controller automatically updates deployment image tags when new images are pushed to ACR:

```yaml
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImageRepository
metadata:
  name: my-app
  namespace: flux-system
spec:
  image: myregistry.azurecr.io/my-app
  interval: 1m
  secretRef:
    name: acr-auth

---
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImagePolicy
metadata:
  name: my-app
  namespace: flux-system
spec:
  imageRepositoryRef:
    name: my-app
  policy:
    semver:
      range: 1.x.x
```

## Evidence

- `Azure/gitops/clusters/` — FluxCD bootstrap directory scaffolded
- `Azure/gitops/infrastructure/` — Infrastructure manifests directory scaffolded
- `Azure/gitops/applications/` — Base + overlay directories scaffolded
- `Azure/terraform/modules/gitops/` — FluxCD installation module scaffolded
