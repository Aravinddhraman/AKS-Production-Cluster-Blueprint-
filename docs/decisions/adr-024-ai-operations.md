# ADR-024: Azure OpenAI for AI-Assisted Operations

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Alerts are abundant, but context is scarce. When a Prometheus alert fires, the ops engineer gets: "Node CPU > 90% for 5 minutes" — but not "why" or "what to do about it." AI-assisted operations can bridge this gap.

## Decision

We integrate **Azure OpenAI GPT-4** into the observability pipeline to generate incident summaries from Prometheus alerts, using Azure Functions as the bridge between monitoring and AI.

## Rationale

### Azure OpenAI in the Pipeline

**Pros:**
- Reduces MTTR — AI-generated runbook suggestions get engineers to resolution faster
- Reduces alert fatigue — raw alert noise becomes structured, actionable intelligence
- Demonstrates forward-thinking — AIOps is a rising hiring requirement
- Azure-native — Azure OpenAI integrates with Azure Monitor, Key Vault, and Azure Functions
- Feasible today — GPT-4 can reliably summarize logs and suggest triage steps

**Cons:**
- Additional cost (~$0.03 per 1K tokens, low volume for operational use)
- AI summaries may miss context — human review still required
- Requires careful prompt engineering for reliable outputs

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Static runbooks only** | Runbooks are essential but don't adapt to specific incidents. AI tailors the response to actual metrics. |
| **Custom ML anomaly detection** | Possible but requires training data and ML expertise. Azure OpenAI provides general-purpose intelligence out of the box. |
| **GitHub Copilot in the IDE** | Useful for code, but not for real-time operations. Azure OpenAI in the alert pipeline is the right place |

## Consequences

- Azure Function triggered by Alertmanager webhook
- Function queries Kusto logs, builds a prompt, calls Azure OpenAI
- AI-generated summary posted to Teams incident channel
- Includes: suspected root cause, recommended triage steps, relevant Grafana links
- This is a demonstration feature — real production use would need guardrails and confidence scoring

## References

- [Azure OpenAI Documentation](https://learn.microsoft.com/en-us/azure/cognitive-services/openai/)
- [Alertmanager Webhook Receiver](https://prometheus.io/docs/alerting/latest/configuration/#webhook_config)
