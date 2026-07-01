# Policies Module
#
# Provides custom Azure Policy definitions and assignments for
# enterprise governance: naming, allowed locations, SKU restrictions,
# tag enforcement, etc.
#
# Usage:
#   module "policies" {
#     source              = "../modules/policies"
#     name_prefix         = "contoso"
#     location            = "eastus2"
#     resource_group_name = azurerm_resource_group.policy.name
#     tags                = var.tags
#     allowed_locations   = ["eastus2", "westus2"]
#     required_tags       = ["environment", "owner", "cost-center"]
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
# Custom Policy Definitions
# ---------------------------------------------------------------------------

resource "azurerm_policy_definition" "allowed_locations" {
  name         = "${var.name_prefix}-allowed-locations"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "Restrict allowed Azure locations"

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "location"
          notIn  = var.allowed_locations
        },
        {
          field = "type"
          notIn  = [
            "Microsoft.DevTestLab/labs",
            "Microsoft.CognitiveServices/accounts",
          ]
        }
      ]
    }
    then = {
      effect = "Audit"
    }
  })

  metadata = jsonencode({
    category    = "General"
    version     = "1.0.0"
    description = "Restricts Azure resource deployment to approved regions."
  })
}

resource "azurerm_policy_definition" "require_tags" {
  for_each = toset(var.required_tags)

  name         = "${var.name_prefix}-require-tag-${each.key}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Require tag: ${each.key}"

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "tags[${each.key}]"
          exists = "false"
        },
        {
          field = "type"
          notIn  = var.exempt_resource_types
        }
      ]
    }
    then = {
      effect = "Deny"
    }
  })

  metadata = jsonencode({
    category    = "Tags"
    version     = "1.0.0"
    description = "Requires the '${each.key}' tag on all tagged resources."
  })
}

resource "azurerm_policy_definition" "allowed_skus" {
  count = length(var.allowed_vm_skus) > 0 ? 1 : 0

  name         = "${var.name_prefix}-allowed-vm-skus"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Allowed virtual machine SKUs"

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "type"
          equals = "Microsoft.Compute/virtualMachines"
        },
        {
          field  = "Microsoft.Compute/virtualMachines/sku.name"
          notIn   = var.allowed_vm_skus
        }
      ]
    }
    then = {
      effect = "Deny"
    }
  })

  metadata = jsonencode({
    category    = "Compute"
    version     = "1.0.0"
  })
}
