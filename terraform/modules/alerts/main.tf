# Azure Alerts Module
#
# Provides metric alert rules and action groups for Azure Monitor.
# Used alongside the monitor module to define alerting thresholds.
#
# Usage:
#   module "alerts" {
#     source              = "../modules/alerts"
#     name_prefix         = "contoso"
#     resource_group_name = azurerm_resource_group.monitor.name
#     log_analytics_workspace_id = module.monitor.log_analytics_workspace_id
#
#     action_group_ids = {
#       "oncall" = azurerm_monitor_action_group.oncall.id
#     }
#
#     metric_alerts = {
#       "high_cpu_nodes" = {
#         description     = "Node CPU > 90%"
#         severity        = 2
#         frequency       = "PT1M"
#         window_size     = "PT5M"
#         aggregation     = "Maximum"
#         operator        = "GreaterThan"
#         threshold       = 90
#         target_resource = azurerm_kubernetes_cluster.main.id
#         metric_name     = "cpuUsagePercentage"
#       }
#     }
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

# ---------------------------------------------------------------------------
# Action Groups
# ---------------------------------------------------------------------------

resource "azurerm_monitor_action_group" "oncall" {
  name                = "${var.name_prefix}-ag-oncall"
  resource_group_name = var.resource_group_name
  short_name          = "oncall"

  email_receiver {
    name          = "ops-team"
    email_address = var.oncall_email
  }

  tags = var.tags
}

# ---------------------------------------------------------------------------
# Metric Alerts
# ---------------------------------------------------------------------------

resource "azurerm_monitor_metric_alert" "custom" {
  for_each = var.metric_alerts

  name                = "${var.name_prefix}-alert-${each.key}"
  resource_group_name = var.resource_group_name
  severity            = each.value.severity
  frequency           = each.value.frequency
  window_size         = each.value.window_size
  description         = each.value.description

  scopes = [each.value.target_resource]

  criteria {
    metric_namespace = "Microsoft.ContainerService/managedClusters"
    metric_name      = each.value.metric_name
    aggregation      = each.value.aggregation
    operator         = each.value.operator
    threshold        = each.value.threshold
  }

  action {
    action_group_id = azurerm_monitor_action_group.oncall.id
  }
}
