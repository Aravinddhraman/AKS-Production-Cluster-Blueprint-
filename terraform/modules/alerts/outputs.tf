output "alert_ids" {
  description = "Map of alert names to resource IDs."
  value       = { for k, v in azurerm_monitor_metric_alert.custom : k => v.id }
}

output "action_group_id" {
  description = "On-call action group resource ID."
  value       = azurerm_monitor_action_group.oncall.id
}
