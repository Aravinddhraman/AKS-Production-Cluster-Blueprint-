output "front_door_id" {
  description = "Front Door resource ID."
  value       = azurerm_front_door.main.id
}

output "front_door_hostname" {
  description = "Front Door default hostname."
  value       = azurerm_front_door.frontend_endpoint[0].host_name
}

output "waf_policy_id" {
  description = "WAF policy resource ID (null if WAF disabled)."
  value       = try(azurerm_web_application_firewall_policy.main[0].id, null)
}
