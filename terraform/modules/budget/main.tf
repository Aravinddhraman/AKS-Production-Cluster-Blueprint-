# Budget Module
#
# Provides Azure Cost Management budgets at subscription or RG scope
# with alert notifications at configurable thresholds.
#
# Usage:
#   module "budget" {
#     source              = "../modules/budget"
#     name_prefix         = "contoso"
#     resource_group_id   = azurerm_resource_group.main.id
#     subscription_id     = data.azurerm_client_config.current.subscription_id
#     amount              = 5000
#     notification_emails = ["team@contoso.com"]
#     tags                = var.tags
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

resource "azurerm_consumption_budget_resource_group" "rg" {
  for_each            = toset(var.resource_group_names)
  name                = "${var.name_prefix}-rg-budget-${each.key}"
  resource_group_id   = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${each.key}"
  amount              = var.amount
  time_grain          = "Monthly"

  notification {
    enabled           = true
    threshold         = 50
    threshold_type    = "Actual"
    operator          = "GreaterThan"
    contact_emails    = var.notification_emails
  }

  notification {
    enabled           = true
    threshold         = 80
    threshold_type    = "Actual"
    operator          = "GreaterThan"
    contact_emails    = var.notification_emails
  }

  notification {
    enabled           = true
    threshold         = 100
    threshold_type    = "Actual"
    operator          = "GreaterThan"
    contact_emails    = var.notification_emails
  }

  tags = var.tags
}

resource "azurerm_consumption_budget_subscription" "subscription" {
  count               = var.subscription_id != "" ? 1 : 0
  name                = "${var.name_prefix}-sub-budget"
  subscription_id     = var.subscription_id
  amount              = var.subscription_amount
  time_grain          = "Monthly"

  notification {
    enabled           = true
    threshold         = 50
    threshold_type    = "Actual"
    operator          = "GreaterThan"
    contact_emails    = var.notification_emails
  }

  notification {
    enabled           = true
    threshold         = 80
    threshold_type    = "Actual"
    operator          = "GreaterThan"
    contact_emails    = var.notification_emails
  }

  tags = var.tags
}
