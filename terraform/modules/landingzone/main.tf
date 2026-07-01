# Landing Zone Module
#
# Provides Azure Landing Zone components: Management Group hierarchy,
# Subscription design, Policy Assignments, RBAC, Tagging, and Budgets.
#
# Usage:
#   module "landing_zone" {
#     source              = "../modules/landingzone"
#     root_mg_name        = "Contoso-MG"
#     topology_name       = "Contoso-Topology"
#     location            = "eastus2"
#     tags                = var.tags
#
#     # Subscription IDs to join to the MG
#     subscriptions       = [
#       "00000000-0000-0000-0000-000000000000",
#       "11111111-1111-1111-1111-111111111111",
#     ]
#
#     # Policy set assignment
#     policy_set_assignments = {
#       "Contoso-Policy-Set" = "/providers/Microsoft.Authorization/policySetDefinitions/.../versions/default"
#     }
#
#     # RBAC role assignments
#     role_assignments = {
#       "platform-team-contributor" = {
#         role_definition_id = "/providers/Microsoft.Authorization/roleDefinitions/b24988ac-6180-42a0-ab88-20f7382dd24c"
#         principal_id       = "22222222-2222-2222-2222-222222222222"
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
# Management Group Hierarchy
# ---------------------------------------------------------------------------

resource "azurerm_management_group" "root" {
  display_name               = var.root_mg_display_name
  name                       = var.root_mg_name
  group_id                   = var.root_mg_name
  parent_management_group_id = data.azurerm_client_config.current.tenant_id
  depends_on                 = [azurerm_management_group_subscription_association.platform]

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_management_group" "platform" {
  display_name               = "Platform"
  name                       = "${var.root_mg_name}-platform"
  group_id                   = "${var.root_mg_name}-platform"
  parent_management_group_id = azurerm_management_group.root.group_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_management_group" "connectivity" {
  display_name               = "Connectivity"
  name                       = "${var.root_mg_name}-connectivity"
  group_id                   = "${var.root_mg_name}-connectivity"
  parent_management_group_id = azurerm_management_group.platform.group_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_management_group" "identity" {
  display_name               = "Identity"
  name                       = "${var.root_mg_name}-identity"
  group_id                   = "${var.root_mg_name}-identity"
  parent_management_group_id = azurerm_management_group.platform.group_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_management_group" "management" {
  display_name               = "Management"
  name                       = "${var.root_mg_name}-management"
  group_id                   = "${var.root_mg_name}-management"
  parent_management_group_id = azurerm_management_group.platform.group_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_management_group" "workload" {
  display_name               = "Workloads"
  name                       = "${var.root_mg_name}-workloads"
  group_id                   = "${var.root_mg_name}-workloads"
  parent_management_group_id = azurerm_management_group.platform.group_id

  lifecycle {
    create_before_destroy = true
  }
}

# Assisted Landing Zone topology MG (wrapper for enterprise scale)
resource "azurerm_management_group" "sandbox" {
  for_each = toset(var.management_group_child_names)

  display_name               = each.value
  name                       = "${var.root_mg_name}-${lower(each.key)}"
  group_id                   = "${var.root_mg_name}-${lower(each.key)}"
  parent_management_group_id = azurerm_management_group.workload.group_id

  lifecycle {
    create_before_destroy = true
  }
}

# ---------------------------------------------------------------------------
# Subscription Assignment to MG
# ---------------------------------------------------------------------------

resource "azurerm_management_group_subscription_association" "platform" {
  count          = length(var.subscription_ids)

  management_group_id = azurerm_management_group.platform.id
  subscription_id     = var.subscription_ids[count.index]
}

# ---------------------------------------------------------------------------
# Policy Assignment (Enterprise Policy Set)
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "policy" {
  name     = "${var.name_prefix}-mgmt-policy"
  location = var.location

  tags = merge(var.tags, {
    Purpose = "Landing Zone Policy Management"
  })
}

# Custom policy definition for naming standards
resource "azurerm_policy_definition" "naming_standard" {
  name         = "naming-standard"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "Enforce naming standard for resources"

  policy_rule = <<POLICY
    {
      "if": {
        "not": {
          "field": "[concat('tags[', parameters('tagName'), ']')]",
          "exists": "true"
        }
      },
      "then": {
        "effect": "deny"
      }
    }
  POLICY

  metadata = <<METADATA
    {
      "category": "General",
      "version": "1.0.0"
    }
  METADATA

  parameters = <<PARAMETERS
    {
      "tagName": {
        "type": "String",
        "metadata": {
          "displayName": "Tag name to enforce",
          "description": "The name of the tag that must be present"
        },
        "defaultValue": "owner"
      }
    }
  PARAMETERS
}

# Policy assignment on the root MG (cast to subscription level for enforcement)
resource "azurerm_policy_assignment" "naming_standard" {
  name                 = "${var.name_prefix}-naming-standard"
  policy_definition_id = azurerm_policy_definition.naming_standard.id
  scope                = azurerm_resource_group.policy.id

  parameters = jsonencode({
    "tagName" = {
      value = "owner"
    }
  })
}

# Policy assignment for allowed locations
resource "azurerm_policy_assignment" "allowed_locations" {
  name                 = "${var.name_prefix}-allowed-locations"
  policy_definition_id = data.azurerm_policy_definition.allowed_locations.id
  scope                = azurerm_resource_group.policy.id

  parameters = jsonencode({
    "listOfAllowedLocations" = {
      value = var.allowed_locations
    }
  })
}

# ---------------------------------------------------------------------------
# Budget Alerts
# ---------------------------------------------------------------------------

resource "azurerm_consumption_budget_resource_group" "budget" {
  for_each = toset(var.budget_resource_groups)

  name              = "${var.name_prefix}-rg-budget-${each.key}"
  resource_group_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${each.key}"
  amount            = var.budget_amount
  time_grain        = "Monthly"

  notification {
    enabled       = true
    threshold     = 50
    threshold_type = "Actual"
    operator      = "GreaterThan"
  }

  notification {
    enabled       = true
    threshold     = 80
    threshold_type = "Actual"
    operator      = "GreaterThan"
  }

  notification {
    enabled       = true
    threshold     = 100
    threshold_type = "Actual"
    operator      = "GreaterThan"
  }

  tags = var.tags
}

# ---------------------------------------------------------------------------
# RBAC
# ---------------------------------------------------------------------------

# Apply the user-assigned identity's role assignments
resource "azurerm_role_assignment" "contributor" {
  for_each             = { for k, v in var.role_assignments : k => v if v.role == "Contributor" }
  scope                = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  role_definition_name = "Contributor"
  principal_id         = each.value.principal_id
}

resource "azurerm_role_assignment" "reader" {
  for_each             = { for k, v in var.role_assignments : k => v if v.role == "Reader" }
  scope                = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  role_definition_name = "Reader"
  principal_id         = each.value.principal_id
}

# ---------------------------------------------------------------------------
# Tagging
# ---------------------------------------------------------------------------

locals {
  default_tags = merge(var.tags, {
    LandingZone    = "EnterpriseScale"
    ManagedBy      = "Terraform"
    CreatedDate    = format("%s", timestamp())
  })
}

resource "azurerm_management_group_policy_assignment" "tags" {
  count              = length(var.management_group_policy_assignment_ids)
  name               = "apply-tags-${count.index}"
  policy_definition_id = azurerm_policy_definition.naming_standard.id
  management_group_id = azurerm_management_group.platform.id

  depends_on = [azurerm_management_group.root]
}
