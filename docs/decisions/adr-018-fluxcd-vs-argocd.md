# ADR-018: Why FluxCD vs ArgoCD

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

GitOps is essential for production Kubernetes deployments. The two leading GitOps operators are FluxCD and ArgoCD. We needed to choose one for this blueprint.

## Decision

We selected **FluxCD** as the GitOps operator for this blueprint.

## Rationale

### FluxCD

**Pros:**
- Lighter weight — fewer components, smaller resource footprint in the cluster
- Native Kubernetes integration — uses CRDs that are less invasive
- Better multi-tenancy — supports GitRepository scoping and secrets per tenant
- Image Automation Controller — automatic image tag updates in GitOps manifests (no manual pipeline step)
- Simpler contributor experience — fewer concepts to learn
- CNCF graduated project with strong backing from Weaveworks

**Cons:**
- Smaller community compared to ArgoCD
- Fewer third-party integrations and plugins

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **ArgoCD** | Excellent UX and visualization, but heavier (App of Apps pattern, many CRDs). Better for teams that want a centralized operations dashboard. We chose Flux for its lighter footprint and better image automation story. ArgoCD is a valid alternative for organizations with dedicated platform teams. |

## Consequences

- GitOps manifests follow FluxCD conventions (Kustomization, GitRepository, HelmRelease)
- Image Automation Controller eliminates manual image tag updates in GitOps
- FluxCD watches Git repositories for changes — no `flux reconcile` needed

## References

- [FluxCD Documentation](https://fluxcd.io/docs/)
- [CNCF Landscape](https://landscape.cncf.io/)
