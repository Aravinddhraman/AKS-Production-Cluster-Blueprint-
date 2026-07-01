output "allowed_locations_policy_id" {
  description = "Allowed locations custom policy ID."
  value       = azurerm_policy_definition.allowed_locations.id
}

output "required_tag_policy_ids" {
  description = "Map of required tag names to their policy definition IDs."
  value       = { for k, v in azurerm_policy_definition.require_tags : k => v.id }
}

output "allowed_vm_skus_policy_id" {
  description = "Allowed VM SKUs policy ID."
  value       = try(azurerm_policy_definition.allowed_skus[0].id, null)
}
