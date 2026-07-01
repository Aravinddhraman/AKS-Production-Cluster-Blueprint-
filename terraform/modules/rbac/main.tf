# RBAC Module
#
# Provides reusable role assignments at subscription, resource group,
# and resource scopes using Azure built-in roles.
#
# Usage:
#   module "rbac" {
#     source              = "../modules/rbac"
#     role_assignments = {
#       "platform-team" = {
#         scope       = "/subscriptions/<sub-id>"
#         role_definition_id = "Contributor"
#         principal_id = "<group-or-user-object-id>"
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

data "azurerm_client_config" "current" {}

resource "azurerm_role_assignment" "custom" {
  for_each             = var.role_assignments
  scope                = each.value.scope
  role_definition_name = each.value.role_definition_id
  principal_id         = each.value.principal_id

  skip_service_principal_aad_check = each.value.skip_service_principal_aad_check
}
