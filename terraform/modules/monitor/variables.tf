variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "location" {
  description = "Azure region for monitoring resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for monitoring resources."
  type        = string
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}

variable "create_log_analytics" {
  description = "Whether to create a new Log Analytics workspace."
  type        = bool
  default     = true
}

variable "existing_log_analytics_id" {
  description = "Existing Log Analytics Workspace ID (used if create_log_analytics is false)."
  type        = string
  default     = ""
}

variable "sku" {
  description = "Log Analytics workspace SKU."
  type        = string
  default     = "PerGB2018"
}

variable "retention_days" {
  description = "Log and metric retention period in days."
  type        = number
  default     = 30
}

variable "aks_resource_id" {
  description = "AKS cluster resource ID for diagnostic settings."
  type        = string
  default     = ""
}

variable "keyvault_resource_id" {
  description = "Key Vault resource ID for diagnostic settings."
  type        = string
  default     = ""
}
