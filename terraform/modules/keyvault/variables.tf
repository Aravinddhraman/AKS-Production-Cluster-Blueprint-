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

variable "sku_name" {
  description = "Key Vault SKU (Premium for HSM-backed keys, Standard for software)"
  type        = string
  default     = "Standard"
}

variable "enabled_for_deployment" {
  description = "Allow virtual machines to retrieve certificates stored as secrets"
  type        = bool
  default     = false
}

variable "enabled_for_disk_encryption" {
  description = "Allow Disk Encryption to retrieve secrets"
  type        = bool
  default     = false
}

variable "enabled_for_template_deployment" {
  description = "Allow Resource Manager to retrieve secrets"
  type        = bool
  default     = false
}

variable "purge_protection_enabled" {
  description = "Enable purge protection (prevents permanent deletion for retention period)"
  type        = bool
  default     = true
}

variable "soft_delete_retention_days" {
  description = "Retention period for soft-deleted vaults (days, 7-90)"
  type        = number
  default     = 90
}

variable "access_policy_azure_ad_enabled" {
  description = "Enable Azure AD access policy (default true for RBAC)"
  type        = bool
  default     = true
}

variable "default_rbac_roles" {
  description = "Map of principal IDs to role definitions to assign (e.g., Key Vault Contributor, Secrets User)"
  type        = map(string)
  default     = {}
}

variable "optional_secrets" {
  description = "Map of optional secret names to values to create in Key Vault (won't fail if null)"
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "subnet_id" {
  description = "ID of the subnet for private endpoint (optional)"
  type        = string
  default     = null
}

variable "private_dns_zone_id" {
  description = "ID of the private DNS zone for Key Vault (optional)"
  type        = string
  default     = null
}

variable "network_acls" {
  description = "Network ACL configuration for Key Vault (default bypass Azure services)"
  type        = object({
    bypass                     = set(string)
    default_action             = string
    ip_rules                   = list(string)
    virtual_network_subnet_ids = list(string)
  })
  default = {
    bypass                     = ["AzureServices"]
    default_action             = "Deny"
    ip_rules                   = []
    virtual_network_subnet_ids = []
  }
}
