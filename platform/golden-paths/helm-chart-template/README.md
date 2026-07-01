# Standardized Helm Chart Template

This is the golden-path Helm chart template that all development teams should use
as the starting point for their applications. It enforces platform conventions:

- Non-root container (uid 1000)
- Read-only root filesystem
- Resource requests and limits (required by Gatekeeper)
- Health probes (liveness, readiness, startup)
- Prometheus metrics endpoint
- Graceful shutdown (preStop hook + terminationGracePeriodSeconds)
- ServiceAccount with Workload Identity federation support
- Horizontal Pod Autoscaler (configurable)
- Pod Disruption Budget

## Usage

```bash
# Create a new service from this template
cp -r platform/golden-paths/helm-chart-template my-service/chart
cd my-service/chart
# Update values.yaml with your service configuration
# Update templates/ with your deployment spec
```

## Structure

```
helm-chart-template/
├── Chart.yaml              # Chart metadata
├── values.yaml             # Default values (override per environment)
├── templates/
│   ├── deployment.yaml     # Deployment with security defaults
│   ├── service.yaml        # ClusterIP service
│   ├── hpa.yaml            # Horizontal Pod Autoscaler
│   ├── pdb.yaml            # Pod Disruption Budget
│   ├── serviceaccount.yaml # ServiceAccount + Workload Identity
│   ├── networkpolicy.yaml  # Default deny-all, allow required
│   └── _helpers.tpl        # Template helpers
└── README.md               # Chart documentation
```
