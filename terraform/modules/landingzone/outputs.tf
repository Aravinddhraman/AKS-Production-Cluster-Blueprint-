output "root_mg_id" {
  description = "Root Management Group resource ID."
  value       = azurerm_management_group.root.id
}

output "platform_mg_id" {
  description = "Platform Management Group resource ID."
  value       = azurerm_management_group.platform.id
}

output "connectivity_mg_id" {
  description = "Connectivity Management Group resource ID."
  value       = azurerm_management_group.connectivity.id
}

output "identity_mg_id" {
  description = "Identity Management Group resource ID."
  value       = azurerm_management_group.identity.id
}

output "management_mg_id" {
  description = "Management Management Group resource ID."
  value       = azurerm_management_group.management.id
}

output "workload_mg_id" {
  description = "Workload Management Group resource ID."
  value       = azurerm_management_group.workload.id
}

output "naming_policy_assignment_id" {
  description = "Policy assignment ID for the naming standard."
  value       = azurerm_policy_assignment.naming_standard.id
}

output "allowed_locations_policy_assignment_id" {
  description = "Policy assignment ID for allowed locations."
  value       = azurerm_policy_assignment.allowed_locations.id
}

output "policy_rg_id" {
  description = "Resource group ID for policy resources."
  value       = azurerm_resource_group.policy.id
}
