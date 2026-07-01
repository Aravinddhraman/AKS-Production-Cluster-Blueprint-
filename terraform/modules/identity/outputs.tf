output "managed_identity_id" {
  description = "Resource ID of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.identity.id
}

output "managed_identity_client_id" {
  description = "Client ID of the managed identity (for Workload Identity annotations)"
  value       = azurerm_user_assigned_identity.identity.client_id
}

output "managed_identity_principal_id" {
  description = "Principal ID of the managed identity (for RBAC assignments)"
  value       = azurerm_user_assigned_identity.identity.principal_id
}

output "federated_credential_id" {
  description = "Resource ID of the federated identity credential"
  value       = azurerm_federated_identity_credential.fedcred.id
}

output "acr_pull_role_assignment_id" {
  description = "Role assignment ID for ACR pull access"
  value       = azurerm_role_assignment.acr_pull.id
}

output "key_vault_secrets_user_role_assignment_id" {
  description = "Role assignment ID for Key Vault Secrets User"
  value       = azurerm_role_assignment.kv_secrets_user.id
}

output "additional_role_assignment_ids" {
  description = "Map of additional role assignment IDs"
  value = {
    for name, ra in azurerm_role_assignment.additional :
    name => ra.id
  }
}

output "rotation_automation_account_id" {
  description = "Automation Account ID for secret rotation (if enabled)"
  value       = var.secret_rotation_enabled ? azurerm_automation_account.rotation[0].id : null
}

output "rotation_runbook_id" {
  description = "Runbook ID for secret rotation (if enabled)"
  value       = var.secret_rotation_enabled ? azurerm_automation_runbook.rotation[0].id : null
}
