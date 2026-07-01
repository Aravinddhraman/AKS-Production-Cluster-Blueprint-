# Environment Configuration - Development
environment = "dev"
location    = "eastus2"

# Naming prefix for all resources (lowercase, alphanumeric only)
name_prefix = "ocl-dev"

# Resource tags applied to all resources
tags = {
  Environment   = "Development"
  Project       = "aks-production-blueprint"
  ManagedBy     = "Terraform"
  CostCenter    = "Engineering"
}

# Networking Configuration
vnet_address_space = "10.1.0.0/16"

subnet_config = {
  system = { cidr = "10.1.0.0/19"  nsg = "system"  delegation = "Microsoft.ContainerService/managedClusters" }
  workload = { cidr = "10.1.32.0/19" nsg = "workload" delegation = null }
  ingress = { cidr = "10.1.64.0/19" nsg = "ingress" delegation = null }
  endpoints = { cidr = "10.1.96.0/24" nsg = "endpoints" delegation = null }
  jumpbox = { cidr = "10.1.97.0/24" nsg = "jumpbox" delegation = null }
}

# ACR Configuration
acr_sku              = "Standard"
acr_admin_enabled    = true  # For dev convenience
acr_retention_days   = 7

# Key Vault Configuration
key_vault_sku               = "Standard"
key_vault_purge_protection  = true
key_vault_soft_delete_days  = 7
key_vault_access_policy_azure_ad_enabled = true

# Azure Container Apps (for demo-side applications)
container_apps_environment_location = "eastus2"
container_apps_environment_zone_redundant = false

# Managed Identity & Workload Identity
identity_principal_id = null  # Will be auto-created

# AKS Configuration
aks_cluster_name          = "${var.name_prefix}-aks"
aks_kubernetes_version    = "1.30"
aks_network_plugin        = "azure"
aks_network_policy        = "calico"
aks_private_cluster_enabled = false  # Dev cluster public for easier access
aks_enable_azure_policy    = true
aks_workload_identity_enabled = true
aks_oidc_issuer_enabled   = true
aks_default_node_pool_name = "system"
aks_default_node_pool_vm_size = "Standard_DS3_v2"
aks_default_node_pool_node_count = 3
aks_default_node_pool_enable_auto_scaling = true
aks_default_node_pool_min_count = 1
aks_default_node_pool_max_count = 5
aks_default_node_pool_availability_zones = ["1", "2", "3"]
aks_user_node_pool_name = "user"
aks_user_node_pool_vm_size = "Standard_DS4_v2"
aks_user_node_pool_node_count = 1
aks_user_node_pool_enable_auto_scaling = true
aks_user_node_pool_min_count = 0
aks_user_node_pool_max_count = 10
aks_user_node_pool_availability_zones = ["1", "2", "3"]
aks_spot_node_pool_enabled = false  # Disable spot in dev for stability
aks_enable_monitoring      = true
aks_azure_monitor_workspace_resource_id = null  # Will be auto-created

# Monitoring Configuration
log_analytics_retention_days = 30
enable_prometheus            = true
enable_grafana               = true
grafana_admin_password       = ""  # Auto-generated if empty

# GitOps Configuration
gitops_repo_url   = "https://github.com/your-org/aks-gitops-repo"
gitops_branch     = "main"
gitops_cluster_name = "dev"
flux_version      = "2.2.0"

# Backup Configuration (Velero)
backup_enabled               = true
velero_schedule_enabled      = true
velero_schedule_cron         = "0 2 * * *"
velero_retention_days        = 7
velero_snapshot_volumes      = false
velero_default_volumes_to_fs_backup = true
velero_version               = "5.2.0"
