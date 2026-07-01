output "profile_ids" {
  description = "Traffic Manager profile IDs."
  value       = { for k, v in azurerm_traffic_manager_profile.main : k => v.id }
}

output "profile_names" {
  description = "Traffic Manager profile FQDNs."
  value       = { for k, v in azurerm_traffic_manager_profile.main : k => v.fqdn }
}
