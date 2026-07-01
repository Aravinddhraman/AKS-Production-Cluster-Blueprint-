output "cost_export_id" {
  description = "Cost management export resource ID."
  value       = try(azurerm_cost_management_export.monthly.id, null)
}
