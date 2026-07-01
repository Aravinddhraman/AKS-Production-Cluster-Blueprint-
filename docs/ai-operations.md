# AI Operations (AIOps)

AI Operations is a standout feature that almost no portfolio project includes. This blueprint integrates Azure OpenAI and smart alerting to transform raw monitoring data into actionable intelligence — reducing MTTR and preventing alert fatigue.

## Components

| Component | Tool | Purpose |
|-----------|------|---------|
| **Log Anomaly Detection** | Azure Monitor + Kusto queries | Detect unusual patterns in logs before they become incidents |
| **Automatic Incident Summary** | Azure OpenAI / GPT-4 | Generate runbook suggestions and root-cause hypotheses from alerts |
| **Copilot for AKS** | GitHub Copilot + Azure AI | AI-assisted cluster troubleshooting and remediation |
| **Kusto AI Queries** | Azure Monitor / Log Analytics | Natural language log queries — "Show me pods restarting in the last hour" |
| **Azure OpenAI Integration** | Azure OpenAI Service | Chatbot for operations dashboard with cluster-aware context |

## Architecture

```
┌──────────────────────────────────────────────┐
│              Observability Pipeline            │
│                                               │
│  Prometheus ──► Alertmanager ──► OnCall        │
│       │                                       │
│       ▼                                       │
│  Fluent Bit ──► Loki ──► Azure Monitor (Logs) │
│                                               │
└──────────────────────────────────────────────┘
              │
              ▼
┌──────────────────────────────────────────────┐
│          AI Operations Layer                   │
│                                               │
│  1. Anomaly Detection                         │
│     Azure Monitor Anomaly Detection Rules     │
│     └─► Alert: "CPU anomaly in batch ns"      │
│                                               │
│  2. Incident Summarization                     │
│     Alert fires ──► Trigger Azure Function     │
│     └─► Query last 30 min of logs             │
│     └─► Prompt: "Summarize this incident"     │
│     └─► Azure OpenAI ──► Incident summary     │
│     └─► Post to Teams / Slack                  │
│                                               │
│  3. Kusto AI Query                             │
│     Ops engineer asks: "Why are pods failing?" │
│     └─► Kusto AI generates query               │
│     └─► Renders chart in Grafana              │
│                                               │
│  4. Ops Chatbot                                │
│     "Show cluster health"                      │
│     └─► Azure OpenAI + AKS API                │
│     └─► Natural language response with links   │
└──────────────────────────────────────────────┘
```

## AI-Assisted Incident Flow

```
Alert: HighNodeCPU fires (node ip-10-0-1-42, CPU 95%)
    │
    ▼
Azure Function triggered by Alert webhook
    │
    ▼
Queries Azure Monitor (last 30 min of Kusto logs)
    │
    ▼
Prompt to Azure OpenAI:
    "An AKS node is experiencing sustained CPU pressure.
    Logs: [truncated recent log entries]
    Generate: (1) incident summary, (2) suspected cause,
    (3) recommended triage steps"
    │
    ▼
Azure OpenAI response:
    "Node ip-10-0-1-42 CPU at 95% for 30 min.
     Suspected: runaway CronJob in 'batch' namespace
     running every 5 min without resource limits.
     Recommendation: kubectl top pods -n batch,
     review CronJob schedule, enforce resource limits."
    │
    ▼
Posted to Teams incident channel with:
    - Direct link to Grafana dashboard
    - One-click kubectl commands (run via Azure Function)
    - Suggested runbook links
    │
    ▼
Ops engineer gets AI-suggested remediation
    instead of raw metrics dump
```

## Kusto AI Query Examples

```kusto
// Natural language: "Which pods have restarted the most in the last hour?"
InsightsMetrics
| where TimeGenerated > ago(1h)
| where Name == "kube_pod_container_status_restarts_total"
| summarize Restarts = sum(Val) by Tags.ClusterName, Tags.PodName
| top 10 by Restarts desc

// Natural language: "What's the error rate per namespace?"
AzureDiagnostics
| where TimeGenerated > ago(1h)
| where Category == "kube-apiserver"
| summarize ErrorRate = countif(httpStatusCode >= 400) by namespace_s
| order by ErrorRate desc
```

## Azure Open Integration Template

Azure OpenAI is used via an Azure Function triggered by Prometheus alerts:

```python
# functions/incident_summarizer/__init__.py
import azure.functions as func
import openai
import os

async def main(req: func.HttpRequest) -> func.HttpResponse:
    alert = req.get_json()

    # Query recent logs
    logs = query_kusto(alert["node"])

    # Generate AI summary
    response = openai.ChatCompletion.create(
        engine = os.environ["OPENAI_DEPLOYMENT"],
        messages = [
            {
                "role": "system",
                "content": "You are an Azure AKS SRE assistant."
            },
            {
                "role": "user",
                "content": f"Alert: {alert['description']}\nLogs: {logs}\n"
                           "Provide: (1) summary, (2) likely cause, "
                           "(3) remediation steps."
            }
        ],
        max_tokens = 500,
        temperature = 0.3,
    )

    summary = response.choices[0].message.content
    return func.HttpResponse(summary, mimetype="text/plain")
```

## Ops Chatbot

A Grafana plugin or custom dashboard widget provides a chat interface:

```
User: "Show me the top 5 most resource-hungry pods"
Bot:  "Here are the top 5 by CPU request:"
      "1. batch/etl-job — 2000m CPU (2 cores requested)"
      "2. api/web-app — 1000m CPU"
      "→ Recommendation: batch pods should use VPA to right-size"

User: "What's the Velero backup status?"
Bot:  "Last backup: 4 hours ago — SUCCESS"
      "Next scheduled: in 2 hours"
      "Retention: 30 days"
      "Storage usage: 45 GB / 100 GB"
```

## Interview Talking Point

> "I integrated Azure OpenAI into the observability stack via an Azure Function that's triggered by Prometheus alerts. When a node CPU alert fires, the function queries the last 30 minutes of logs, sends them to GPT-4, and posts an AI-generated incident summary to Teams — including suspected root cause and suggested remediation steps. For ops engineers, this turns raw alert noise into actionable intelligence."

## AI Operations ADR

See [ADR-024: Azure OpenAI for AI-Assisted Operations](docs/decisions/adr-024-ai-operations.md) for the full rationale.
