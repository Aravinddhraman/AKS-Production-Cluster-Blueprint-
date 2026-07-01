variable "name_prefix" {
  description = "Shared prefix for diagnostic setting names."
  type        = string
}

variable "target_resource_id" {
  description = "Azure resource ID to collect diagnostics from."
  type        = string
}

variable "target_resource_name" {
  description = "Friendly name of the target resource (used in setting name)."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics Workspace ID for log destination."
  type        = string
}

variable "storage_account_id" {
  description = "Optional storage account ID for diagnostics."
  type        = string
  default     = ""
}

variable "eventhub_authorization_rule_id" {
  description = "Optional Event Hub authorization rule ID."
  type        = string
  default     = ""
}

variable "log_categories" {
  description = "Log categories to enable."
  type = list(object({
    category = string
    retention_days = number
  }))
  default = []
}

variable "metric_categories" {
  description = "Metric categories to enable."
  type = list(object({
    category = string
    retention_days = number
  }))
  default = []
}
