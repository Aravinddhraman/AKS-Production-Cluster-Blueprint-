# ADR-021: Why Grafana vs Azure Monitor Dashboards

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

There are two primary options for dashboards: Azure Monitor workbooks/templates, and Grafana (self-managed or via AMA). We evaluated which to use for infrastructure and application dashboards.

## Decision

We use **Grafana** as the primary visualization layer, with Azure Monitor/Log Analytics as the data source for Azure-native metrics.

## Rationale

### Grafana

**Pros:**
- Multi-datasource — unifies Prometheus metrics, Loki logs, Tempo traces, and Azure Monitor in one place
- Panel library — extensive visualization options (heatmaps, gauges, tables, timeseries)
- Dashboard as code — Grafana dashboards stored as JSON in the repo
- Team familiarity — Grafana is the Kubernetes observability standard
- Alerting — Grafana supports unified alerting across data sources

**Cons:**
- Self-managed — requires patching, backup, HA configuration
- Learning curve for complex dashboard authoring

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Azure Monitor Workbooks** | Good for Azure-native data, but limited multi-source capability, less customizable, and workbooks are not easily version-controlled as code. |
| **Azure Monitor Visualization only** | Too basic for advanced use cases like topology maps, correlation across data sources, and custom RED/USE dashboards. |

## Consequences

- Grafana loaded with Prometheus + Loki + Tempo data sources
- Azure Monitor metrics accessed via the Grafana Azure Monitor plugin
- Dashboards stored in the repo under `monitoring/grafana/dashboards/`
- Alertmanager handles routing (Slack, Teams, PagerDuty)

## References

- [Grafana Documentation](https://grafana.com/docs/)
- [Azure Monitor Integration](https://grafana.com/docs/grafana/latest/datasources/azuremonitor/)
