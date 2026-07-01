# ADR-020: Why Azure Firewall vs NSGs-Only

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Enterprise environments need tiered network security. The question is whether NSGs alone are sufficient or whether Azure Firewall (Standard or Premium) should be deployed for centralized traffic inspection and filtering.

## Decision

We deploy **Azure Firewall in conjunction with NSGs** — NSGs at the subnet level for basic segmentation, and Azure Firewall for centralized outbound traffic control, FQDN filtering, and threat intelligence.

## Rationale

### Azure Firewall

**Pros:**
- Centralized traffic inspection — single point for logging and policy enforcement
- FQDN filtering — control outbound by domain name, not just IP
- TLS inspection (Premium tier) — decrypt, inspect, re-encrypt HTTPS traffic
- Threat Intelligence — built-in Microsoft threat intelligence feed
- Azure Monitor integration — full logging of allowed/denied traffic
- SNAT exhaustion prevention — predictable outbound IPs for AKS

**Cons:**
- Additional cost (~$1,200/month for Standard, ~$3,000/month for Premium)
- Additional latency (~1-2ms)
- Additional operational complexity (policy management)

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **NSGs Only** | NSGs work at the subnet NIC level. They cannot filter by FQDN, cannot log at the flow level, and do not centrally manage policies. Sufficient for basic segmentation, but not for enterprise compliance requirements. |
| **NVAs (Network Virtual Appliances)** | Third-party firewalls (Palo Alto, Fortinet) add cost and management burden. Azure Firewall is the managed equivalent. |

## Consequences

- NSGs remain at subnet level for east-west segmentation
- Azure Firewall (Standard) filters north-south traffic
- AKS outbound traffic routes through NAT Gateway (predictable IP)
- Azure Firewall Premium adds TLS inspection and IDPS for compliance

## References

- [Azure Firewall Documentation](https://learn.microsoft.com/en-us/azure/firewall/)
- [AKS Outbound Traffic Documentation](https://learn.microsoft.com/en-us/azure/aks/limit-egress-traffic)
