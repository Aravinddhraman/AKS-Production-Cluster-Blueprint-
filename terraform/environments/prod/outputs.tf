output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "Resource group ID"
  value       = azurerm_resource_group.main.id
}

output "location" {
  description = "Azure region"
  value       = var.location
}

# Networking outputs
output "vnet_id" {
  description = "Virtual Network ID"
  value       = module.networking.vnet_id
}

output "vnet_name" {
  description = "Virtual Network name"
  value       = module.networking.vnet_name
}

output "subnet_ids" {
  description = "Map of subnet names to IDs"
  value       = module.networking.subnet_ids
}

# ACR outputs
output "acr_name" {
  description = "Container Registry name"
  value       = module.acr.acr_name
}

output "acr_login_server" {
  description = "ACR login server"
  value       = module.acr.acr_login_server
}

output "acr_id" {
  description = "Container Registry resource ID"
  value       = module.acr.acr_id
}

# Key Vault outputs
output "key_vault_name" {
  description = "Key Vault name"
  value       = module.keyvault.key_vault_name
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = module.keyvault.key_vault_uri
}

output "key_vault_id" {
  description = "Key Vault resource ID"
  value       = module.keyvault.key_vault_id
}

# Identity outputs
output "managed_identity_client_id" {
  description = "Managed Identity client ID"
  value       = module.identity.managed_identity_client_id
}

output "managed_identity_principal_id" {
  description = "Managed Identity principal ID"
  value       = module.identity.managed_identity_principal_id
}

# AKS outputs
output "aks_name" {
  description = "AKS cluster name"
  value       = module.aks.aks_name
}

output "aks_id" {
  description = "AKS cluster resource ID"
  value       = module.aks.aks_id
}

output "aks_fqdn" {
  description = "AKS cluster FQDN (private endpoint if enabled)"
  value       = module.aks.aks_fqdn
}

output "kube_config" {
  description = "Kubeconfig for the cluster"
  value       = module.aks.kube_config
  sensitive   = true
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL for Workload Identity"
  value       = module.aks.oidc_issuer_url
}

output "oidc_issuer_thumbprint" {
  description = "OIDC issuer thumbprint"
  value       = module.aks.oidc_issuer_thumbprint
}

# Monitoring outputs
output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = module.monitoring.log_analytics_workspace_id
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace name"
  value       = module.monitoring.log_analytics_workspace_name
}

output "prometheus_enabled" {
  description = "Whether Prometheus is deployed"
  value       = module.monitoring.prometheus_release_name != null
}

output "grafana_enabled" {
  description = "Whether Grafana is deployed"
  value       = module.monitoring.grafana_enabled
}

output "grafana_service_url" {
  description = "Grafana service URL (internal)"
  value       = module.monitoring.grafana_service_url
}

# GitOps outputs
output "flux_namespace" {
  description = "FluxCD namespace"
  value       = module.gitops.flux_namespace
}

output "gitrepo_infrastructure" {
  description = "Infrastructure GitRepository name"
  value       = module.gitops.gitrepo_infrastructure_name
}

output "gitrepo_applications" {
  description = "Applications GitRepository name"
  value       = module.gitops.gitrepo_applications_name
}

# Backup outputs
output "velero_enabled" {
  description = "Whether Velero is enabled"
  value       = module.backup.velero_release_name != null
}

output "velero_namespace" {
  description = "Velero namespace"
  value       = module.backup.velero_namespace
}

output "backup_storage_account" {
  description = "Storage account for backups"
  value       = module.backup.storage_account_name
}

output "backup_schedule" {
  description = "Backup schedule name (if enabled)"
  value       = module.backup.backup_schedule_name
}
