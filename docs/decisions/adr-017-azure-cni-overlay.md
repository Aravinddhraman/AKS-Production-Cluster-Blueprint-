# ADR-017: Why Azure CNI Overlay vs Kubenet vs Cilium

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

The choice of CNI (Container Network Interface) plugin significantly affects cluster performance, network policy capabilities, IP address management, and operational complexity. We evaluated three options for the AKS cluster networking layer.

## Decision

We selected **Azure CNI Overlay** as the default CNI for this blueprint, with Calico as the network policy engine.

## Rationale

### Azure CNI Overlay

**Pros:**
- Pods get IPs from a separate overlay CIDR (not the VNet CIDR), avoiding IP exhaustion in large clusters
- Better integration with Azure networking — seamless private endpoint support
- Network policies enforced through Calico (separate but complementary)
- Native Azure CNI plugin — supported and maintained by Microsoft
- Lower latency than Kubenet for pod-to-pod communication

**Cons:**
- More complex than Kubenet
- Requires more IP planning (overlay CIDR + VNet CIDR)

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Kubenet** | Simple but slower pod networking, no native private endpoint support, limited network policy enforcement. Suitable only for development/test clusters, not production. |
| **Cilium** | Excellent for eBPF-based networking and advanced observability. However, Cilium's eBPF datapath adds complexity and requires kernel support considerations. We chose Calico + Azure CNI as the proven, widely-adopted option. Cilium is noted as a future upgrade path. |

## Consequences

- Pods are assigned IPs from `10.244.0.0/16` (overlay), separate from VNet `10.0.0.0/8`
- Calico CNI enforces network policies at L3/L4 with optional FQDN filtering
- Pod-to-pod traffic is fast (overlay network)
- Private endpoints for ACR/Key Vault use VNet IPs
- Tied to AKS's CNI configuration — migration away from Azure CNI is non-trivial

## References

- [AKS CNI Documentation](https://learn.microsoft.com/en-us/azure/aks/configure-azure-cni)
- [Calico Network Policy](https://learn.microsoft.com/en-us/azure/aks/use-azure-policy)
