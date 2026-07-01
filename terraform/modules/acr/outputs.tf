output "acr_id" {
  description = "ID of the Azure Container Registry"
  value       = azurerm_container_registry.acr.id
}

output "acr_name" {
  description = "Name of the Azure Container Registry"
  value       = azurerm_container_registry.acr.name
}

output "acr_login_server" {
  description = "Login server URL for the ACR"
  value       = azurerm_container_registry.acr.login_server
}

output "acr_resource_group" {
  description = "Resource group containing the ACR"
  value       = azurerm_container_registry.acr.resource_group_name
}

output "acr_location" {
  description = "Location of the ACR"
  value       = azurerm_container_registry.acr.location
}

output "private_endpoint_id" {
  description = "ID of the private endpoint (if created)"
  value       = var.subnet_id != null && var.private_dns_zone_id != null ? azurerm_private_endpoint.acr_pe[0].id : null
}

output "private_endpoint_ip" {
  description = "Private endpoint IP address (if created)"
  value       = var.subnet_id != null && var.private_dns_zone_id != null ? azurerm_private_endpoint_acr.acr_pe[0].private_service_connection[0].private_ip_address : null
}
