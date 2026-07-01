variable "location" {
  description = "Azure region location"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "aks_oidc_issuer_url" {
  description = "OIDC issuer URL from the AKS cluster (for federated credential)"
  type        = string
}

variable "aks_client_id" {
  description = "Client ID of the AKS cluster's managed identity (for federated credential)"
  type        = string
}

variable "acr_resource_id" {
  description = "Resource ID of the ACR for granting pull access"
  type        = string
}

variable "key_vault_id" {
  description = "Resource ID of the Key Vault for granting secrets access"
  type        = string
}

variable "additional_role_assignments" {
  description = "Map of principal IDs to role definition IDs for additional permissions"
  type        = map(string)
  default     = {}
}

variable "secret_rotation_enabled" {
  description = "Enable automatic secret rotation (via automation account or logic app)"
  type        = bool
  default     = false
}

variable "rotation_schedule" {
  description = "Cron schedule for secret rotation (if enabled)"
  type        = string
  default     = "0 0 1 * *" # Monthly on the 1st
}
