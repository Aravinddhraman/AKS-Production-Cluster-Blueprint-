# AKS Cluster Module Variables

# General
variable "location" {
  description = "Azure region location"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for naming resources; used as AKS cluster name"
  type        = string
}

variable "dns_prefix" {
  description = "DNS prefix for the AKS cluster"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.30"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# Networking
variable "network_plugin" {
  description = "Network plugin (azure or kubenet)"
  type        = string
  default     = "azure"
}

variable "network_policy" {
  description = "Network policy (calico or none)"
  type        = string
  default     = "calico"
}

variable "private_cluster_enabled" {
  description = "Enable private cluster"
  type        = bool
  default     = true
}

variable "pod_cidr" {
  description = "Pod CIDR range (e.g., 10.244.0.0/16)"
  type        = string
  default     = "10.244.0.0/16"
}

variable "service_cidr" {
  description = "Service CIDR range (e.g., 10.245.0.0/24)"
  type        = string
  default     = "10.245.0.0/24"
}

variable "dns_service_ip" {
  description = "DNS service IP for the cluster"
  type        = string
  default     = "10.0.0.10"
}

variable "docker_bridge_cidr" {
  description = "Docker bridge CIDR"
  type        = string
  default     = "172.17.0.1/16"
}

variable "subnet_ids" {
  description = "Map of subnet names to IDs. Must include 'system' and 'workload' keys."
  type        = map(string)
}

variable "allowed_api_ip_ranges" {
  description = "Allowed IP ranges for API server access (empty = private only)"
  type        = list(string)
  default     = []
}

# Identity & RBAC
variable "oidc_issuer_enabled" {
  description = "Enable OIDC issuer for Workload Identity"
  type        = bool
  default     = true
}

variable "workload_identity_enabled" {
  description = "Enable Workload Identity integration"
  type        = bool
  default     = true
}

variable "workload_identity_id" {
  description = "Resource ID of user-assigned managed identity to attach to cluster (optional)"
  type        = string
  default     = ""
}

variable "aad_admin_group_ids" {
  description = "Azure AD admin group object IDs for cluster administrator access"
  type        = list(string)
  default     = []
}

variable "enable_azure_policy" {
  description = "Enable Azure Policy add-on"
  type        = bool
  default     = true
}

variable "managed_identity_client_id" {
  description = "Client ID of managed identity (optional, for backward compatibility)"
  type        = string
  default     = ""
}

variable "managed_identity_object_id" {
  description = "Object ID of managed identity (optional, for backward compatibility)"
  type        = string
  default     = ""
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID for monitoring"
  type        = string
  default     = ""
}

# Default Node Pool (System)
variable "default_node_pool_name" {
  description = "System node pool name"
  type        = string
  default     = "system"
}

variable "default_node_pool_vm_size" {
  description = "VM size for system node pool"
  type        = string
}

variable "default_node_pool_node_count" {
  description = "Initial node count for system pool (used if autoscaling disabled)"
  type        = number
  default     = 3
}

variable "default_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for system pool"
  type        = bool
  default     = true
}

variable "default_node_pool_min_count" {
  description = "Minimum nodes in system pool"
  type        = number
  default     = 1
}

variable "default_node_pool_max_count" {
  description = "Maximum nodes in system pool"
  type        = number
  default     = 10
}

variable "default_node_pool_availability_zones" {
  description = "Availability zones for system pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "default_node_pool_os_disk_type" {
  description = "OS disk type for system pool"
  type        = string
  default     = "Managed"
}

variable "default_node_pool_os_disk_size_gb" {
  description = "OS disk size in GB for system pool"
  type        = number
  default     = 128
}

variable "default_node_pool_max_pods" {
  description = "Maximum pods per node for system pool"
  type        = number
  default     = 250
}

# User Node Pool
variable "user_node_pool_name" {
  description = "User node pool name"
  type        = string
  default     = "user"
}

variable "user_node_pool_vm_size" {
  description = "VM size for user node pool"
  type        = string
}

variable "user_node_pool_node_count" {
  description = "Initial node count for user pool"
  type        = number
  default     = 2
}

variable "user_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for user pool"
  type        = bool
  default     = true
}

variable "user_node_pool_min_count" {
  description = "Minimum nodes in user pool"
  type        = number
  default     = 0
}

variable "user_node_pool_max_count" {
  description = "Maximum nodes in user pool"
  type        = number
  default     = 20
}

variable "user_node_pool_availability_zones" {
  description = "Availability zones for user pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "user_node_pool_os_disk_type" {
  description = "OS disk type for user pool"
  type        = string
  default     = "Managed"
}

variable "user_node_pool_os_disk_size_gb" {
  description = "OS disk size in GB for user pool"
  type        = number
  default     = 128
}

variable "user_node_pool_max_pods" {
  description = "Maximum pods per node for user pool"
  type        = number
  default     = 250
}

# Spot Node Pool
variable "spot_node_pool_enabled" {
  description = "Enable spot node pool"
  type        = bool
  default     = true
}

variable "spot_node_pool_vm_size" {
  description = "VM size for spot pool"
  type        = string
}

variable "spot_node_pool_node_count" {
  description = "Initial node count for spot pool"
  type        = number
  default     = 0
}

variable "spot_node_pool_eviction_policy" {
  description = "Eviction policy for spot pool"
  type        = string
  default     = "Delete"
}

variable "spot_node_pool_priority" {
  description = "Priority for spot pool"
  type        = string
  default     = "Spot"
}

variable "spot_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for spot pool"
  type        = bool
  default     = true
}

variable "spot_node_pool_min_count" {
  description = "Minimum nodes in spot pool"
  type        = number
  default     = 0
}

variable "spot_node_pool_max_count" {
  description = "Maximum nodes in spot pool"
  type        = number
  default     = 50
}

variable "spot_node_pool_availability_zones" {
  description = "Availability zones for spot pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "spot_node_pool_os_disk_type" {
  description = "OS disk type for spot pool"
  type        = string
  default     = "Managed"
}

variable "spot_node_pool_os_disk_size_gb" {
  description = "OS disk size in GB for spot pool"
  type        = number
  default     = 128
}

variable "spot_node_pool_max_pods" {
  description = "Maximum pods per node for spot pool"
  type        = number
  default     = 250
}
