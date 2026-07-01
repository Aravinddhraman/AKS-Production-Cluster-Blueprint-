variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus2"
}

variable "name_prefix" {
  description = "Prefix for all resource names (lowercase, alphanumeric)"
  type        = string
  default     = "ocl-prod"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment = "Production"
    Project     = "aks-production-blueprint"
    ManagedBy   = "Terraform"
    DR          = "Enabled"
  }
}

# ─────────────────────────────────────────────────────────────────
# Networking
# ─────────────────────────────────────────────────────────────────

variable "vnet_address_space" {
  description = "CIDR for VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_config" {
  description = "Subnet configuration map: name -> {cidr, nsg, delegation}"
  type = map(object({
    cidr       = string
    nsg        = string
    delegation = string
  }))
  default = {
    system = { cidr = "10.0.0.0/19", nsg = "system", delegation = "Microsoft.ContainerService/managedClusters" }
    workload = { cidr = "10.0.32.0/19", nsg = "workload", delegation = null }
    ingress = { cidr = "10.0.64.0/19", nsg = "ingress", delegation = null }
    endpoints = { cidr = "10.0.96.0/24", nsg = "endpoints", delegation = null }
    jumpbox = { cidr = "10.0.97.0/24", nsg = "jumpbox", delegation = null }
  }
}

# ─────────────────────────────────────────────────────────────────
# ACR
# ─────────────────────────────────────────────────────────────────

variable "acr_sku" {
  description = "ACR SKU (Standard or Premium)"
  type        = string
  default     = "Premium"
}

variable "acr_admin_enabled" {
  description = "Enable admin account on ACR"
  type        = bool
  default     = false
}

variable "acr_retention_days" {
  description = "Days to retain untagged manifests"
  type        = number
  default     = 30
}

variable "acr_network_access" {
  description = "Network access policy for ACR"
  type        = string
  default     = "PrivateEndpoint"
}

# ─────────────────────────────────────────────────────────────────
# Key Vault
# ─────────────────────────────────────────────────────────────────

variable "key_vault_sku" {
  description = "Key Vault SKU (Standard or Premium)"
  type        = string
  default     = "Premium"
}

variable "key_vault_purge_protection" {
  description = "Enable purge protection on Key Vault"
  type        = bool
  default     = true
}

variable "key_vault_soft_delete_days" {
  description = "Soft delete retention in days"
  type        = number
  default     = 90
}

variable "key_vault_access_policy_azure_ad_enabled" {
  description = "Enable Azure AD access policy (RBAC)"
  type        = bool
  default     = true
}

variable "gemini_api_key" {
  description = "Gemini API key (stored in Key Vault)"
  type        = string
  default     = ""
  sensitive   = true
}

# ─────────────────────────────────────────────────────────────────
# Managed Identity
# ─────────────────────────────────────────────────────────────────

variable "identity_principal_id" {
  description = "Optional existing principal ID for identity module"
  type        = string
  default     = null
}

# ─────────────────────────────────────────────────────────────────
# AKS
# ─────────────────────────────────────────────────────────────────

variable "aks_cluster_name" {
  description = "AKS cluster name"
  type        = string
  default     = "ocl-prod-aks"
}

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

variable "aks_default_node_pool_name" {
  description = "Default system node pool name"
  type        = string
  default     = "system"
}

variable "aks_default_node_pool_vm_size" {
  description = "VM size for system node pool"
  type        = string
  default     = "Standard_DS4_v2"
}

variable "aks_default_node_pool_node_count" {
  description = "Initial node count for system pool"
  type        = number
  default     = 3
}

variable "aks_default_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for system pool"
  type        = bool
  default     = true
}

variable "aks_default_node_pool_min_count" {
  description = "Minimum nodes in system pool"
  type        = number
  default     = 3
}

variable "aks_default_node_pool_max_count" {
  description = "Maximum nodes in system pool"
  type        = number
  default     = 10
}

variable "aks_default_node_pool_availability_zones" {
  description = "Availability zones for system pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "aks_user_node_pool_name" {
  description = "User node pool name"
  type        = string
  default     = "user"
}

variable "aks_user_node_pool_vm_size" {
  description = "VM size for user node pool"
  type        = string
  default     = "Standard_DS4_v2"
}

variable "aks_user_node_pool_node_count" {
  description = "Initial node count for user pool"
  type        = number
  default     = 3
}

variable "aks_user_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for user pool"
  type        = bool
  default     = true
}

variable "aks_user_node_pool_min_count" {
  description = "Minimum nodes in user pool"
  type        = number
  default     = 1
}

variable "aks_user_node_pool_max_count" {
  description = "Maximum nodes in user pool"
  type        = number
  default     = 20
}

variable "aks_user_node_pool_availability_zones" {
  description = "Availability zones for user pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "aks_spot_node_pool_enabled" {
  description = "Enable spot node pool"
  type        = bool
  default     = true
}

variable "aks_spot_node_pool_vm_size" {
  description = "VM size for spot pool"
  type        = string
  default     = "Standard_D2s_v3"
}

variable "aks_spot_node_pool_node_count" {
  description = "Initial node count for spot pool"
  type        = number
  default     = 0
}

variable "aks_spot_node_pool_eviction_policy" {
  description = "Eviction policy for spot pool"
  type        = string
  default     = "Delete"
}

variable "aks_spot_node_pool_enable_auto_scaling" {
  description = "Enable autoscaling for spot pool"
  type        = bool
  default     = true
}

variable "aks_spot_node_pool_min_count" {
  description = "Minimum nodes in spot pool"
  type        = number
  default     = 0
}

variable "aks_spot_node_pool_max_count" {
  description = "Maximum nodes in spot pool"
  type        = number
  default     = 50
}

variable "aks_spot_node_pool_availability_zones" {
  description = "Availability zones for spot pool"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "aks_enable_monitoring" {
  description = "Enable Container Insights"
  type        = bool
  default     = true
}

variable "aks_azure_monitor_workspace_resource_id" {
  description = "Log Analytics workspace resource ID"
  type        = string
  default     = null
}

# ─────────────────────────────────────────────────────────────────
# Monitoring
# ─────────────────────────────────────────────────────────────────

variable "log_analytics_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 90
}

variable "enable_prometheus" {
  description = "Deploy Prometheus via kube-prometheus-stack"
  type        = bool
  default     = true
}

variable "enable_grafana" {
  description = "Deploy Grafana"
  type        = bool
  default     = true
}

variable "grafana_admin_username" {
  description = "Grafana admin username"
  type        = string
  default     = "admin"
}

variable "grafana_admin_password" {
  description = "Grafana admin password (auto-generated if empty)"
  type        = string
  default     = ""
  sensitive   = true
}

# ─────────────────────────────────────────────────────────────────
# GitOps
# ─────────────────────────────────────────────────────────────────

variable "gitops_repo_url" {
  description = "Git repository URL for FluxCD"
  type        = string
}

variable "gitops_branch" {
  description = "Git branch to track"
  type        = string
  default     = "main"
}

variable "gitops_cluster_name" {
  description = "Cluster name for GitOps pathing"
  type        = string
  default     = "production"
}

variable "flux_version" {
  description = "Flux Helm chart version"
  type        = string
  default     = "2.2.0"
}

# ─────────────────────────────────────────────────────────────────
# Backup (Velero)
# ─────────────────────────────────────────────────────────────────

variable "backup_enabled" {
  description = "Enable Velero backup"
  type        = bool
  default     = true
}

variable "velero_schedule_enabled" {
  description = "Enable daily backup schedule"
  type        = bool
  default     = true
}

variable "velero_schedule_cron" {
  description = "Cron schedule for daily backups"
  type        = string
  default     = "0 2 * * *"
}

variable "velero_retention_days" {
  description = "Backup retention period in days"
  type        = number
  default     = 90
}

variable "velero_snapshot_volumes" {
  description = "Take volume snapshots (requires CSI)"
  type        = bool
  default     = false
}

variable "velero_default_volumes_to_fs_backup" {
  description = "Use Restic filesystem backup for volumes"
  type        = bool
  default     = true
}

variable "velero_version" {
  description = "Velero Helm chart version"
  type        = string
  default     = "5.2.0"
}

# ─────────────────────────────────────────────────────────────────
# Credentials (External variables via pipeline/secrets)
# ─────────────────────────────────────────────────────────────────

variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
  sensitive   = true
}

variable "tenant_id" {
  description = "Azure Tenant ID"
  type        = string
  sensitive   = true
}

variable "velero_service_principal_id" {
  description = "Velero Service Principal client ID"
  type        = string
  sensitive   = true
}

variable "velero_service_principal_secret" {
  description = "Velero Service Principal client secret"
  type        = string
  sensitive   = true
}
