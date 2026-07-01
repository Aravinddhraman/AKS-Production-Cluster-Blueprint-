output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.key_vault.id
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.key_vault.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault (for API access)"
  value       = azurerm_key_vault.key_vault.vault_uri
}

output "resource_group_name" {
  description = "Resource group containing the Key Vault"
  value       = azurerm_key_vault.key_vault.resource_group_name
}

output "location" {
  description = "Location of the Key Vault"
  value       = azurerm_key_vault.key_vault.location
}

output "private_endpoint_id" {
  description = "ID of the private endpoint (if created)"
  value       = var.subnet_id != null && var.private_dns_zone_id != null ? azurerm_private_endpoint.kv_pe[0].id : null
}

output "private_endpoint_ip" {
  description = "Private endpoint IP address (if created)"
  value       = var.subnet_id != null && var.private_dns_zone_id != null ? azurerm_private_endpoint_kv.kv_pe[0].private_service_connection[0].private_ip_address : null
}

output "secret_ids" {
  description = "Map of secret names to their full resource IDs (for optional secrets)"
  value = {
    for name, secret in azurerm_key_vault_secret.optional :
    name => secret.id
  }
}
