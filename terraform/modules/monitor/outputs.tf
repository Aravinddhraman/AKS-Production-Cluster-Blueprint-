output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace resource ID."
  value       = try(azurerm_log_analytics_workspace.main[0].id, var.existing_log_analytics_id)
}

output "log_analytics_workspace_name" {
  description = "Log Analytics Workspace name."
  value       = try(azurerm_log_analytics_workspace.main[0].name, null)
}
