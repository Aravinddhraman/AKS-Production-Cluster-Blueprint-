# ADR-022: Why Loki vs Elasticsearch vs Log Analytics

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

The blueprint needs a log aggregation solution. Three options were evaluated: Loki (Grafana's log aggregator), Elasticsearch (ELK stack), and Azure Log Analytics.

## Decision

We use **Loki** as the primary log aggregation system for Kubernetes-native logging, with Azure Log Analytics for Azure control plane logs and compliance auditing.

## Rationale

### Loki

**Pros:**
- Lightweight — indexes labels, not full text, reducing storage costs
- Native Grafana integration — log queries alongside metrics and traces
- Fluent Bit native — simple log shipping with labels preserved
- Lower operational overhead than Elasticsearch
- Good enough for most SRE use cases (search by pod, namespace, level)

**Cons:**
- Full-text search is slower than Elasticsearch
- Less mature ecosystem than ELK
- Limited alerting — often paired with Prometheus-based log alerts

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Elasticsearch** | Powerful but heavy — requires significant resources, complex scaling, and operational expertise. Overkill for a blueprint focused on Kubernetes workloads. |
| **Azure Log Analytics** | Excellent for Azure-native services and compliance, but querying experience is less developer-friendly (Kusto), and it's more expensive for high-volume Kubernetes logs. |

## Consequences

- Fluent Bit ships logs to Loki with labels (namespace, pod, container, severity)
- Logs queryable in Grafana alongside metrics and traces
- Azure Log Analytics used for AKS audit logs and Key Vault diagnostics
- Structured logging enforced in app-chart templates (JSON format)

## References

- [Loki Documentation](https://grafana.com/docs/loki/)
- [Fluent Bit to Loki](https://grafana.com/docs/loki/latest/send-data/agent/fluentbit/)
