variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for monitoring resources."
  type        = string
}

variable "oncall_email" {
  description = "Email address for the on-call action group."
  type        = string
}

variable "metric_alerts" {
  description = "Map of metric alert rules to create."
  type = map(object({
    description     = string
    severity        = number
    frequency       = string
    window_size     = string
    aggregation     = string
    operator        = string
    threshold       = number
    target_resource = string
    metric_name     = string
  }))
  default = {}
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
