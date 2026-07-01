output "firewall_id" {
  description = "Azure Firewall resource ID."
  value       = azurerm_firewall.main.id
}

output "firewall_private_ip" {
  description = "Private IP address of the Firewall."
  value       = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "firewall_public_ip" {
  description = "Public IP address of the Firewall."
  value       = azurerm_public_ip.firewall.ip_address
}

output "firewall_policy_id" {
  description = "Firewall Policy resource ID."
  value       = azurerm_firewall_policy.main.id
}

output "firewall_resource_group_name" {
  description = "Resource group containing the Firewall."
  value       = var.resource_group_name
}
