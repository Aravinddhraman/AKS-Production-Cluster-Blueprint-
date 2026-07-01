# Monitoring & Observability

## Observability Pillars

```
Metrics → "What is happening?"
  - Request rate, error rate, latency (RED method)
  - CPU, memory, disk, network (USE method)

Logs → "Why did it happen?"
  - Application logs (structured JSON)
  - Infrastructure logs (AKS, nodes)
  - Audit logs (Azure Activity, K8s audit)

Traces → "Where is the bottleneck?"
  - Distributed traces across microservices
  - HTTP → Service A → Service B → SQL → Redis → External API
```

## Stack Components

```mermaid
graph TB
    subgraph "Collection"
        NE[Node Exporter]
        KSM[Kube State Metrics]
        CAD[cAdvisor]
        NGX[NGINX Metrics]
        OTLP[OpenTelemetry Collector]
        FB[Fluent Bit]
    end

    subgraph "Storage"
        PROM[Prometheus<br/>Time-series metrics]
        LOKI[Loki<br/>Log aggregation]
        LA[Log Analytics<br/>Azure-native]
        TEMPO[Tempo<br/>Trace storage]
    end

    subgraph "Visualization"
        GRAF[Grafana]
        JAEG[Jaeger UI]
    end

    subgraph "Alerting"
        AM[Alertmanager]
        WEB[Webhook → Teams/<br/>Slack/PagerDuty]
    end

    NE --> PROM
    KSM --> PROM
    CAD --> PROM
    NGX --> PROM
    OTLP --> PROM
    OTLP --> TEMPO
    FB --> LOKI
    FB --> LA

    PROM --> GRAF
    LOKI --> GRAF
    TEMPO --> GRAF
    TEMPO --> JAEG

    PROM --> AM --> WEB

    style PROM fill:#e1f5fe
    style GRAF fill:#fff3e0
    style OTLP fill:#e8f5e8
```

## Prometheus Configuration

### Scrape Targets

| Target | Port | Interval | Metrics |
|--------|------|----------|---------|
| Node Exporter | 9100 | 15s | CPU, memory, disk, network |
| Kube State Metrics | 8080 | 15s | Deployments, pods, nodes, services |
| cAdvisor | 8080 | 15s | Container CPU, memory, network |
| NGINX Ingress | 9113 | 15s | Request rate, latency, status codes |
| Application | 8080 | 10s | Custom business metrics |
| OpenTelemetry Collector | 8889 | 10s | Received spans, exporters |

### Alert Rules

```yaml
# monitoring/alertmanager/rules/alerts.yaml
groups:
  - name: node_alerts
    interval: 30s
    rules:
      - alert: HighNodeCPU
        expr: 100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 90
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High CPU on {{ $labels.instance }}"
          description: "CPU usage is above 90% for 5 minutes"

      - alert: HighNodeMemory
        expr: (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100 > 90
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High memory on {{ $labels.instance }}"

      - alert: NodeNotReady
        expr: kube_node_status_condition{condition="Ready", status="true"} == 0
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "Node {{ $labels.node }} is not ready"

  - name: pod_alerts
    interval: 30s
    rules:
      - alert: PodCrashLooping
        expr: rate(kube_pod_container_status_restarts_total[15m]) > 5
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "Pod {{ $labels.pod }} is crash looping"

      - alert: PodPending
        expr: kube_pod_status_phase{phase="Pending"} == 1
        for: 10m
        labels:
          severity: warning
        annotations:
          summary: "Pod {{ $labels.pod }} has been pending for 10m"

      - alert: PodOOMKilled
        expr: kube_pod_container_status_last_terminated_reason{reason="OOMKilled"} == 1
        for: 0m
        labels:
          severity: critical
        annotations:
          summary: "Pod {{ $labels.pod }} OOM killed"

  - name: deployment_alerts
    interval: 30s
    rules:
      - alert: DeploymentReplicasMismatch
        expr: kube_deployment_spec_replicas != kube_deployment_status_available_replicas
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Deployment {{ $labels.deployment }} replica mismatch"

  - name: ingress_alerts
    interval: 30s
    rules:
      - alert: HighIngress5xxRate
        expr: rate(nginx_ingress_controller_requests{status=~"5.."}[5m]) / rate(nginx_ingress_controller_requests[5m]) * 100 > 5
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "High 5xx rate on ingress"

      - alert: HighIngressLatency
        expr: histogram_quantile(0.95, rate(nginx_ingress_controller_request_duration_seconds_bucket[5m])) > 0.5
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High latency on ingress (p95 > 500ms)"

  - name: cert_manager_alerts
    interval: 30s
    rules:
      - alert: CertificateExpirySoon
        expr: certmanager_certificate_expiry_timestamp_seconds - time() < 604800  # 7 days
        for: 0m
        labels:
          severity: warning
        annotations:
          summary: "Certificate {{ $labels.name }} expires in 7 days"

      - alert: CertificateNotReady
        expr: certmanager_certificate_ready_status{condition="False"} == 1
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "Certificate {{ $labels.name }} is not ready"
```

## Grafana Dashboard Provisioning

```json
// monitoring/grafana/dashboards/cluster-overview.json (provisioned)
{
  "dashboard": {
    "title": "AKS Cluster Overview",
    "panels": [
      {
        "title": "Node CPU Usage",
        "targets": [{ "expr": "100 - (avg by(instance) (irate(node_cpu_seconds_total{mode=\"idle\"}[5m])) * 100)" }],
        "type": "graph"
      },
      {
        "title": "Node Memory Usage",
        "targets": [{ "expr": "(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100" }],
        "type": "graph"
      },
      {
        "title": "Pod Restart Rate",
        "targets": [{ "expr": "rate(kube_pod_container_status_restarts_total[5m])" }],
        "type": "graph"
      },
      {
        "title": "Request Rate (RED)",
        "targets": [{ "expr": "rate(nginx_ingress_controller_requests[5m])" }],
        "type": "graph"
      },
      {
        "title": "Error Rate %",
        "targets": [{ "expr": "rate(nginx_ingress_controller_requests{status=~\"5..\"}[5m]) / rate(nginx_ingress_controller_requests[5m]) * 100" }],
        "type": "graph"
      }
    ]
  }
}
```

### Provisioned Dashboards

| Dashboard | Source | Description |
|-----------|--------|-------------|
| AKS Cluster Overview | Provisioned JSON | Node health, pod status, resource utilization |
| Kubernetes / Compute Resources / Pod | Community | Per-pod CPU/memory/network |
| NGINX Ingress | Community | Request rates, latency, error rates, upstream health |
| Prometheus Stats | Built-in | Prometheus self-monitoring |

## OpenTelemetry Distributed Tracing

```
Application Pods (instrumented with OTLP SDK)
    │
    │ HTTP Request received
    │ span.start() → trace_id: abc-123
    │
    ▼
Service A (frontend)
    │ span A → { operation: "handle_request", duration: 45ms }
    │ gRPC call → Service B
    │
    ▼
Service B (api)
    │ span B → child of A, { operation: "process_order", duration: 120ms }
    │ SQL query → Azure SQL
    │
    ▼
Azure SQL
    │ span C → child of B, { operation: "query_orders", duration: 30ms }
    │ Redis lookup
    │
    ▼
Redis Cache
    │ span D → child of B, { operation: "cache_get", duration: 2ms }
    │ External API call
    │
    ▼
External Payment API
    │ span E → child of B, { operation: "charge", duration: 250ms }
    │
    ▼
All spans exported to OTLP Collector
    │
    ▼
Jaeger UI / Grafana Tempo
    → Flame graph: see exactly where time was spent
    → Identify bottlenecks: external API at 250ms?
```

### Trace Instrumentation

```javascript
// Node.js application example
const { NodeSDK } = require('@opentelemetry/sdk-node');
const { getNodeAutoInstrumentations } = require('@opentelemetry/auto-instrumentations-node');

const sdk = new NodeSDK({
  instrumentations: [getNodeAutoInstrumentations()],
  serviceName: 'my-app',
  traceExporter: new OTLPTraceExporter({
    url: 'http://otel-collector:4317'
  }),
});

sdk.start();
```

## Log Shipping

```
Application (Winston/structured JSON)
    │
    ├── Stdout → Fluent Bit DaemonSet (sidecar or hostPath)
    │
    ├── Azure Monitor Agent (AMA)
    │   └── Log Analytics workspace
    │
    └── File output → DailyRotateFile
        └── ~/.aks-blueprint/logs/

Fluent Bit pipeline:
  [INPUT] tail path=/var/log/containers/*.log
    → [PARSER] json_parser (multiline, docker format)
    → [FILTER] kubernetes (add pod labels, namespace)
    → [FILTER] grep (exclude debug logs)
    → [OUTPUT] loki (labels: namespace, pod, severity)
    → [OUTPUT] prometheus_exporter (log-based metrics)
```

## SLO Definitions

| SLO | Target | Measurement |
|-----|--------|-------------|
| Availability | 99.9% | `1 - (error_requests / total_requests)` over 30d |
| Latency (p99) | < 500ms | `histogram_quantile(0.99, request_duration_seconds)` |
| Error Rate | < 0.1% | `rate(http_requests_total{status=~"5.."}[5m])` |
| Deployment Success | > 99% | FluxCD sync success rate |

## Evidence

- `Azure/monitoring/` — Directory scaffolded (fluent-bit, loki, prometheus, grafana, alertmanager)
- `Azure/terraform/modules/monitoring/` — Terraform module scaffolded
- All alert rules, dashboard JSON, and tool configs will be implemented in Phase 3/5
