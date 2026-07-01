# Azure Monitor Module
#
# Provides Azure Monitor diagnostic settings and Log Analytics Workspace
# for centralized logging and monitoring of Azure resources.
#
# Usage:
#   module "monitor" {
#     source              = "../modules/monitor"
#     name_prefix         = "contoso"
#     location            = "eastus2"
#     resource_group_name = azurerm_resource_group.monitor.name
#     tags                = var.tags
#
#     # Optional: create a separate Log Analytics workspace
#     create_log_analytics = true
#     sku                  = "PerGB2018"
#
#     # Diagnostic settings for AKS
#     aks_resource_id      = azurerm_kubernetes_cluster.main.id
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
# Log Analytics Workspace (optional)
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.create_log_analytics ? 1 : 0
  name                = "${var.name_prefix}-logs"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = var.sku
  retention_in_days   = var.retention_days

  tags = var.tags
}

# ---------------------------------------------------------------------------
# Diagnostic Settings
# ---------------------------------------------------------------------------

# AKS diagnostic settings → Log Analytics
resource "azurerm_monitor_diagnostic_setting" "aks" {
  count                      = var.aks_resource_id != "" ? 1 : 0
  name                       = "${var.name_prefix}-aks-diag"
  target_resource_id         = var.aks_resource_id
  log_analytics_workspace_id = var.create_log_analytics ? azurerm_log_analytics_workspace.main[0].id : var.existing_log_analytics_id

  enabled_log {
    category = "kube-apiserver"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  enabled_log {
    category = "kube-controller-manager"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  enabled_log {
    category = "kube-scheduler"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  enabled_log {
    category = "kube-audit"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  metric {
    category = "AllMetrics"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  depends_on = [azurerm_log_analytics_workspace.main]
}

# Key Vault diagnostic settings
resource "azurerm_monitor_diagnostic_setting" "keyvault" {
  count                      = var.keyvault_resource_id != "" ? 1 : 0
  name                       = "${var.name_prefix}-kv-diag"
  target_resource_id         = var.keyvault_resource_id
  log_analytics_workspace_id = var.create_log_analytics ? azurerm_log_analytics_workspace.main[0].id : var.existing_log_analytics_id

  enabled_log {
    category = "AuditEvent"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }

  metric {
    category = "AllMetrics"
    retention_policy {
      enabled = true
      days    = var.retention_days
    }
  }
}
