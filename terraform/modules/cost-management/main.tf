# Cost Management Module
#
# Provides Azure Cost Management budgets and recommendations integration
# for tracking and optimizing cloud spend.
#
# Usage:
#   module "cost_management" {
#     source              = "../modules/cost-management"
#     name_prefix         = "contoso"
#     subscription_id     = data.azurerm_client_config.current.subscription_id
#     resource_group_ids  = { "platform" = azurerm_resource_group.platform.id }
#     monthly_budget      = 10000
#     notification_emails = ["team@contoso.com"]
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

data "azurerm_client_config" "current" {}

# ---------------------------------------------------------------------------
# Cost Analysis Export
# ---------------------------------------------------------------------------

resource "azurerm_cost_management_export" "monthly" {
  name                = "${var.name_prefix}-cost-export"
  scope               = "/subscriptions/${var.subscription_id}"
  delivery_info {
    destination = var.storage_account_id
  }
  recurrence        = "Monthly"
  recurrence_period = 30
  format           = "Csv"
}

# Cost management scheduled actions (budget alerts via automation)
# Note: Azure Cost Management budgets are created via the budget module.
# This module creates the export configuration and cost analysis views.
