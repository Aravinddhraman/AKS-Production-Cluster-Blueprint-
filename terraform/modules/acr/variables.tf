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

variable "sku" {
  description = "ACR SKU (Premium recommended for private endpoints and security features)"
  type        = string
  default     = "Premium"
}

variable "admin_enabled" {
  description = "Whether admin account is enabled (use false with Workload Identity)"
  type        = bool
  default     = false
}

variable "retention_policy_days" {
  description = "Number of days to retain untagged manifests"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "subnet_id" {
  description = "ID of the subnet for private endpoint (optional)"
  type        = string
  default     = null
}

variable "private_dns_zone_id" {
  description = "ID of the private DNS zone for ACR (optional)"
  type        = string
  default     = null
}

variable "network_access" {
  description = "Network access policy (PublicEndpoint, PrivateEndpoint, or Disabled)"
  type        = string
  default     = "PrivateEndpoint"
}

variable "trust_policy" {
  description = "Trust policy for content trust (enabled uses Notary)"
  type        = object({
    enabled = bool
  })
  default = {
    enabled = false
  }
}

variable "export_policy" {
  description = "Export policy for pipeline artifacts"
  type        = object({
    enabled = bool
  })
  default = {
    enabled = true
  }
}
