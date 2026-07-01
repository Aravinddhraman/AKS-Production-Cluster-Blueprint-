variable "root_mg_name" {
  description = "Root Management Group name (alphanumeric, hyphens only)."
  type        = string
}

variable "root_mg_display_name" {
  description = "Root Management Group display name."
  type        = string
  default     = "Contoso Enterprise"
}

variable "location" {
  description = "Azure region for Landing Zone resources."
  type        = string
}

variable "name_prefix" {
  description = "Shared prefix for all Landing Zone resource names."
  type        = string
}

variable "subscriptions" {
  description = "Map of subscription IDs to assign to management groups."
  type        = map(string)
  default     = {}
}

variable "policy_set_assignments" {
  description = "Map of policy set definition IDs for enterprise-scale assignment."
  type        = map(string)
  default     = {}
}

variable "role_assignments" {
  description = "Map of RBAC role assignments (principal → role)."
  type = map(object({
    role       = string
    principal_id = string
  }))
  default = {}
}

variable "tags" {
  description = "Common tags applied to all Landing Zone resources."
  type        = map(string)
  default     = {}
}

variable "allowed_locations" {
  description = "List of allowed Azure regions."
  type        = list(string)
  default     = ["eastus2", "westus2"]
}

variable "budget_resource_groups" {
  description = "Resource groups to apply cost budgets to."
  type        = list(string)
  default     = ["contoso-connectivity-rg", "contoso-identity-rg", "contoso-workload-rg"]
}

variable "budget_amount" {
  description = "Monthly budget amount in USD."
  type        = number
  default     = 5000
}

variable "management_group_child_names" {
  description = "List of child Management Group names sandbox environments."
  type        = list(string)
  default     = ["Sandbox", "Dev", "NonProduction", "Production"]
}

variable "management_group_policy_assignment_ids" {
  description = "IDs of policy assignments at the management group scope."
  type        = list(string)
  default     = []
}

data "azurerm_client_config" "current" {}

data "azurerm_policy_definition" "allowed_locations" {
  display_name = "Allowed locations"
}
