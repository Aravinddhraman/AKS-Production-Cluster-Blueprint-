# Diagnostics Module
#
# Provides reusable diagnostic settings for Azure resources.
# Sends logs and metrics to Log Analytics, Storage, or Event Hub.
#
# Usage:
#   module "diagnostics" {
#     source                     = "../modules/diagnostics"
#     name_prefix                = "contoso"
#     resource_id                = azurerm_key_vault.main.id
#     workspace_id               = module.monitor.log_analytics_workspace_id
#     storage_account_id         = azurerm_storage_account.main.id
#
#     logs = {
#       "AuditEvent" = { category = "AuditEvent", retention = 30 }
#     }
#     metrics = {
#       "AllMetrics" = { category = "AllMetrics", retention = 30 }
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

resource "azurerm_monitor_diagnostic_setting" "resource" {
  name               = "${var.name_prefix}-diag-${replace(var.target_resource_name, "/", "-")}"
  target_resource_id = var.target_resource_id

  log_analytics_workspace_id = var.log_analytics_workspace_id
  storage_account_id         = var.storage_account_id
  eventhub_authorization_rule_id = var.eventhub_authorization_rule_id

  dynamic "enabled_log" {
    for_each = var.log_categories
    content {
      category = enabled_log.value.category
      retention_policy {
        enabled = true
        days    = enabled_log.value.retention_days
      }
    }
  }

  dynamic "metric" {
    for_each = var.metric_categories
    content {
      category = metric.value.category
      retention_policy {
        enabled = true
        days    = metric.value.retention_days
      }
    }
  }
}
