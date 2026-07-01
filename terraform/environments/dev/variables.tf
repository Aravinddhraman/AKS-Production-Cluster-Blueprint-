variable "environment" {
  type        = string
  description = "Environment name"
  default     = "dev"
}

variable "location" {
  type        = string
  description = "Azure region"
  default     = "eastus"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource naming"
  default     = "aks-dev"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ─────────────────────────────────────────────────────────────────
# AKS Configuration
# ─────────────────────────────────────────────────────────────────

variable "aks_kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.30"
}

variable "aks_network_plugin" {
  description = "Network plugin (azure or kubenet)"
  type        = string
  default     = "azure"
}

variable "aks_network_policy" {
  description = "Network policy (calico or none)"
  type        = string
  default     = "calico"
}

variable "aks_private_cluster_enabled" {
  description = "Enable private cluster"
  type        = bool
  default     = true
}

variable "pod_cidr" {
  description = "Pod CIDR range"
  type        = string
  default     = "10.244.0.0/16"
}

variable "service_cidr" {
  description = "Service CIDR range"
  type        = string
  default     = "10.245.0.0/24"
}

variable "aks_default_node_pool_vm_size" {
  description = "VM size for system node pool"
  type        = string
  default     = "Standard_B2s"
}

variable "aks_default_node_pool_availability_zones" {
  description = "Availability zones for system pool"
  type        = list(string)
  default     = ["1", "2"]
}

variable "aks_user_node_pool_vm_size" {
  description = "VM size for user node pool"
  type        = string
  default     = "Standard_B2s"
}

variable "aks_user_node_pool_availability_zones" {
  description = "Availability zones for user pool"
  type        = list(string)
  default     = ["1", "2"]
}

variable "aks_spot_node_pool_enabled" {
  description = "Enable spot node pool"
  type        = bool
  default     = false
}

variable "aks_spot_node_pool_vm_size" {
  description = "VM size for spot pool"
  type        = string
  default     = "Standard_B2s"
}

variable "aks_spot_node_pool_availability_zones" {
  description = "Availability zones for spot pool"
  type        = list(string)
  default     = ["1", "2"]
}

variable "aks_enable_azure_policy" {
  description = "Enable Azure Policy add-on"
  type        = bool
  default     = true
}

variable "aks_workload_identity_enabled" {
  description = "Enable Workload Identity"
  type        = bool
  default     = true
}

variable "aks_oidc_issuer_enabled" {
  description = "Enable OIDC issuer"
  type        = bool
  default     = true
}
