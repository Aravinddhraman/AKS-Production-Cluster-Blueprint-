variable "cluster_name" {
  type        = string
  description = "AKS cluster name"
}

variable "location" {
  type        = string
  description = "Azure region"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group name"
}

variable "dns_prefix" {
  type        = string
  description = "DNS prefix for the cluster"
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes version"
  default     = "1.30"
}

variable "system_node_min_count" {
  type        = number
  default     = 3
}

variable "system_node_max_count" {
  type        = number
  default     = 5
}

variable "system_node_vm_size" {
  type        = string
  default     = "Standard_D4s_v5"
}

variable "user_node_min_count" {
  type        = number
  default     = 1
}

variable "user_node_max_count" {
  type        = number
  default     = 20
}

variable "user_node_vm_size" {
  type        = string
  default     = "Standard_D4s_v5"
}

variable "spot_node_min_count" {
  type        = number
  default     = 0
}

variable "spot_node_max_count" {
  type        = number
  default     = 50
}

variable "spot_node_vm_size" {
  type        = string
  default     = "Standard_D4s_v5"
}

variable "system_subnet_id" {
  type        = string
  description = "System node pool subnet ID"
}

variable "workload_subnet_id" {
  type        = string
  description = "Workload node pool subnet ID"
}

variable "dns_service_ip" {
  type        = string
  default     = "10.0.0.10"
}

variable "docker_bridge_cidr" {
  type        = string
  default     = "172.17.0.1/16"
}

variable "service_cidr" {
  type        = string
  default     = "10.240.0.0/16"
}

variable "aad_admin_group_ids" {
  type        = list(string)
  default     = []
}

variable "enable_azure_policy" {
  type        = bool
  default     = true
}

variable "workload_identity_id" {
  type        = string
  default     = ""
}

variable "key_vault_id" {
  type        = string
  default     = ""
}

variable "log_analytics_workspace_id" {
  type        = string
  default     = ""
}

variable "allowed_api_ip_ranges" {
  type        = list(string)
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}
