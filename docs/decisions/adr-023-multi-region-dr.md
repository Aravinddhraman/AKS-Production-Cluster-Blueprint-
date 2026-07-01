# ADR-023: Multi-Region DR with Traffic Manager

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Single-region deployments lack resilience against regional outages. This blueprint needs a multi-region DR strategy that balances cost, RTO/RPO targets, and operational complexity.

## Decision

We implement an **active-passive multi-region DR** strategy using **Traffic Manager** for DNS-based geo-routing, with East US 2 as primary and West US 2 as DR.

## Rationale

### Traffic Manager

**Pros:**
- DNS-level routing with health probes — automatic failover when primary fails health check
- Priority routing — primary endpoint priority 1, DR priority 2
- No proxy overhead — pure DNS, sub-second TTL
- Cost-effective — minimal ongoing cost
- Azure-native — managed service with built-in SLA

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Front Door (active-active)** | Better for active-active scenarios, but higher cost and complexity. Active-passive with Traffic Manager is sufficient for this blueprint and demonstrates the concept. Front Door is a natural upgrade for production scale. |
| **AKS cluster federation** | Complex to manage state consistency between active clusters. Active-passive is simpler and sufficient for the use case. |

## Consequences

- DR cluster pre-provisioned in West US 2 at minimal scale (1-3 nodes)
- ACR Premium geo-replicates container images to West US 2
- Blob Storage uses GRS for Velero backups
- Traffic Manager health probes detect primary failure in ~30 seconds
- Failover RTO: < 2 hours (cluster scaling + Velero restore + DNS propagation)
- Failback: Reverse priority routing after primary recovery

## References

- [Traffic Manager Documentation](https://learn.microsoft.com/en-us/azure/traffic-manager/)
- [Multi-region AKS guidance](https://learn.microsoft.com/en-us/azure/aks/operator-best-practices-provider#consider-multi-region-designs)
