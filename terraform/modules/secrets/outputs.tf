output "application_secret_ids" {
  description = "Map of application secret names to their full resource IDs."
  value       = { for k, v in azurerm_key_vault_secret.app : k => v.id }
}

output "certificate_ids" {
  description = "Map of certificate names to their full resource IDs."
  value       = { for k, v in azurerm_key_vault_certificate.app : k => v.id }
}
