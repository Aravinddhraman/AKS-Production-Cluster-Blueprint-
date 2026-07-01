output "role_assignment_ids" {
  description = "Map of role assignment keys to resource IDs."
  value       = { for k, v in azurerm_role_assignment.custom : k => v.id }
}
