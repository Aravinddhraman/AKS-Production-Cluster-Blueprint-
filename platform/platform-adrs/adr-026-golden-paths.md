# ADR-026: Golden Path Templates for Developer Self-Service

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Developers on the platform need to deploy applications without understanding every
Kubernetes detail. Without standardized templates, each team creates slightly
different Helm charts, Dockerfiles, and CI pipelines — leading to inconsistency,
security gaps, and platform team bottlenecks.

## Decision

We provide **golden path templates** for Helm charts, Dockerfiles, and CI pipelines
that developers can fork and customize. The platform team owns the templates;
development teams own their application configurations.

## Rationale

### Golden Paths

**Pros:**
- Developers ship faster — no need to learn Kubernetes internals
- Platform standards enforced by default (security, observability, cost)
- Reduces platform team review burden — templates already comply
- Consistent experience across all services

**Cons:**
- Templates need maintenance as platform evolves
- Some teams may want to diverge from templates (requires explicit override process)

### Platform/Developer Boundary

| Concern | Owner | Mechanism |
|---------|-------|-----------|
| Cluster networking, DNS, certs | Platform team | Managed via Terraform + GitOps |
| Application deployment config | Development team | Helm values via GitOps PR |
| Container image | Development team | CI pipeline + ACR |
| Resource limits | Shared (platform sets defaults, dev adjusts) | Helm values |
| Security policies | Platform team | Gatekeeper constraints |

## Consequences

- Developers never need kubectl access or cluster credentials
- All changes flow through Git → FluxCD (GitOps)
- Platform team focuses on templates and infrastructure
- Development teams focus on business logic

## References

- [Platform Engineering Principles](https://platformengineering.org/)
