variable "resource_group_name" {
  type        = string
}

variable "aks_cluster_name" {
  type        = string
}

variable "aks_resource_group_name" {
  type        = string
}

variable "cluster_location" {
  type        = string
  default     = "eastus"
}

variable "log_analytics_workspace_name" {
  type        = string
}

variable "log_analytics_retention_days" {
  type        = number
  default     = 30
}

variable "enable_prometheus" {
  type        = bool
  default     = true
}

variable "enable_grafana" {
  type        = bool
  default     = true
}

variable "grafana_admin_username" {
  type        = string
  default     = "admin"
}

variable "grafana_admin_password" {
  type        = string
  sensitive   = true
  default     = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}
