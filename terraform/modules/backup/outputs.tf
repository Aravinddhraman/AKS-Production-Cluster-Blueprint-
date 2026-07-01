output "storage_account_name" {
  description = "Name of the storage account used for backups"
  value       = azurerm_storage_account.velero.name
}

output "storage_account_id" {
  description = "Resource ID of the storage account"
  value       = azurerm_storage_account.velero.id
}

output "storage_container_name" {
  description = "Name of the storage container"
  value       = azurerm_storage_container.velero.name
}

output "velero_namespace" {
  description = "Namespace where Velero is installed"
  value       = helm_release.velero.namespace
}

output "velero_release_name" {
  description = "Helm release name for Velero"
  value       = helm_release.velero.name
}

output "velero_version" {
  description = "Installed Velero version"
  value       = helm_release.velero.version
}

output "backup_schedule_name" {
  description = "Name of the backup schedule CR"
  value       = var.schedule_enabled ? kubernetes_manifest.backup_schedule[0].manifest.metadata.name : null
}

output "backup_storage_location_config" {
  description = "Storage location configuration for backupLocation CR"
  value = {
    provider = "azblob"
    config = {
      resourceGroup    = var.resource_group_name
      storageAccount   = azurerm_storage_account.velero.name
      accountKey       = azurerm_storage_account.velero.primary_access_key
    }
  }
  sensitive = true
}
