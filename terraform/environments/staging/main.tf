terraform {
  required_version = ">= 1.7"
}

# Configure remote state backend (must match bootstrap)
terraform {
  backend "azurerm" {
    resource_group_name   = "ocl-staging-rg"
    storage_account_name  = "oclstagingstate"
    container_name        = "tfstate"
    key                   = "aks-staging.tfstate"
  }
}

provider "azurerm" {
  features {}
}

# Resource Group - will be created by bootstrap if needed
resource "azurerm_resource_group" "main" {
  name     = "ocl-staging-rg"
  location = var.location

  tags = var.tags
}

# Networking Module
module "networking" {
  source = "../../modules/networking"

  location      = var.location
  name_prefix   = "${var.name_prefix}-net"
  resource_group_name = azurerm_resource_group.main.name
  vnet_address_space = var.vnet_address_space
  subnet_config = var.subnet_config

  tags = var.tags
}

# Container Registry
module "acr" {
  source = "../../modules/acr"

  location            = var.location
  name_prefix         = "${var.name_prefix}-acr"
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.acr_sku
  admin_enabled       = var.acr_admin_enabled
  retention_policy_days = var.acr_retention_days
  subnet_id           = module.networking.subnet_ids.endpoints
  private_dns_zone_id = module.networking.private_dns_zone_ids.blob
  network_access      = var.acr_network_access
  tags                = var.tags
}

# Key Vault
module "keyvault" {
  source = "../../modules/keyvault"

  location            = var.location
  name_prefix         = "${var.name_prefix}-kv"
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = var.key_vault_sku
  purge_protection_enabled = var.key_vault_purge_protection
  soft_delete_retention_days = var.key_vault_soft_delete_days
  access_policy_azure_ad_enabled = var.key_vault_access_policy_azure_ad_enabled
  default_rbac_roles = {
    (module.identity.managed_identity_principal_id) = "key_vault_secrets_user"
  }
  optional_secrets = {
    "gemini-api-key" = var.gemini_api_key
  }
  subnet_id           = module.networking.subnet_ids.endpoints
  private_dns_zone_id = module.networking.private_dns_zone_ids.keyvault
  network_acls = {
    bypass                     = ["AzureServices"]
    default_action             = "Deny"
    ip_rules                   = []
    virtual_network_subnet_ids = [module.networking.subnet_ids.endpoints]
  }

  tags = var.tags
}

# Managed Identity for Workload Identity
module "identity" {
  source = "../../modules/identity"

  location            = var.location
  name_prefix         = "${var.name_prefix}-id"
  resource_group_name = azurerm_resource_group.main.name
  aks_oidc_issuer_url = module.aks.oidc_issuer_url
  aks_client_id       = module.aks.managed_identity_client_id
  acr_resource_id     = module.acr.acr_id
  key_vault_id        = module.keyvault.key_vault_id

  tags = var.tags
}

# AKS Cluster
module "aks" {
  source = "../../modules/aks"

  location                            = var.location
  name_prefix                         = var.name_prefix
  resource_group_name                 = azurerm_resource_group.main.name
  dns_prefix                          = "${var.name_prefix}-dns"
  kubernetes_version                 = var.aks_kubernetes_version
  network_plugin                      = var.aks_network_plugin
  network_policy                      = var.aks_network_policy
  private_cluster_enabled             = var.aks_private_cluster_enabled
  enable_azure_policy                 = var.aks_enable_azure_policy
  workload_identity_enabled           = var.aks_workload_identity_enabled
  oidc_issuer_enabled                 = var.aks_oidc_issuer_enabled
  managed_identity_client_id          = module.identity.managed_identity_client_id
  managed_identity_object_id          = module.identity.managed_identity_principal_id
  subnet_ids                          = module.networking.subnet_ids
  pod_cidr                            = "10.244.0.0/16"
  service_cidr                        = "10.245.0.0/24"
  docker_bridge_cidr                  = "172.17.0.1/16"
  default_node_pool_name              = var.aks_default_node_pool_name
  default_node_pool_vm_size           = var.aks_default_node_pool_vm_size
  default_node_pool_node_count        = var.aks_default_node_pool_node_count
  default_node_pool_enable_auto_scaling = var.aks_default_node_pool_enable_auto_scaling
  default_node_pool_min_count         = var.aks_default_node_pool_min_count
  default_node_pool_max_count         = var.aks_default_node_pool_max_count
  default_node_pool_availability_zones = var.aks_default_node_pool_availability_zones
  default_node_pool_os_disk_type     = "Managed"
  default_node_pool_os_disk_size_gb  = 128
  user_node_pool_name                 = var.aks_user_node_pool_name
  user_node_pool_vm_size              = var.aks_user_node_pool_vm_size
  user_node_pool_node_count           = var.aks_user_node_pool_node_count
  user_node_pool_enable_auto_scaling  = var.aks_user_node_pool_enable_auto_scaling
  user_node_pool_min_count            = var.aks_user_node_pool_min_count
  user_node_pool_max_count            = var.aks_user_node_pool_max_count
  user_node_pool_availability_zones   = var.aks_user_node_pool_availability_zones
  spot_node_pool_enabled              = var.aks_spot_node_pool_enabled
  spot_node_pool_vm_size              = var.aks_spot_node_pool_vm_size
  spot_node_pool_node_count           = var.aks_spot_node_pool_node_count
  spot_node_pool_eviction_policy      = var.aks_spot_node_pool_eviction_policy
  spot_node_pool_priority             = "Spot"
  spot_node_pool_enable_auto_scaling  = var.aks_spot_node_pool_enable_auto_scaling
  spot_node_pool_min_count            = var.aks_spot_node_pool_min_count
  spot_node_pool_max_count            = var.aks_spot_node_pool_max_count
  spot_node_pool_availability_zones   = var.aks_spot_node_pool_availability_zones

  tags = var.tags
}

# Security Module (Azure Policy + Gatekeeper)
module "security" {
  source = "../../modules/security"

  resource_group_name    = azurerm_resource_group.main.name
  aks_cluster_name       = module.aks.aks_name
  aks_resource_group_name = azurerm_resource_group.main.name
  log_analytics_workspace_id = module.monitoring.log_analytics_workspace_id

  depends_on = [module.aks]
}

# Monitoring Module
module "monitoring" {
  source = "../../modules/monitoring"

  resource_group_name     = azurerm_resource_group.main.name
  name_prefix             = "${var.name_prefix}-mon"
  aks_cluster_name        = module.aks.aks_name
  aks_resource_group_name = azurerm_resource_group.main.name
  cluster_location        = var.location
  log_analytics_workspace_name = "${var.name_prefix}-law"
  log_analytics_retention_days = var.log_analytics_retention_days
  enable_prometheus       = var.enable_prometheus
  enable_grafana          = var.enable_grafana
  grafana_admin_username  = var.grafana_admin_username
  grafana_admin_password  = var.grafana_admin_password != "" ? var.grafana_admin_password : random_password.grafana[0].result

  depends_on = [module.aks]
}

resource "random_password" "grafana" {
  count       = var.grafana_admin_password == "" ? 1 : 0
  length      = 16
  special     = true
}

# GitOps Module
module "gitops" {
  source = "../../modules/gitops"

  resource_group_name    = azurerm_resource_group.main.name
  name_prefix            = "${var.name_prefix}-gitops"
  aks_cluster_name       = module.aks.aks_name
  aks_resource_group_name = azurerm_resource_group.main.name
  gitops_repo_url        = var.gitops_repo_url
  gitops_branch          = var.gitops_branch
  gitops_cluster_name    = var.gitops_cluster_name
  flux_version           = var.flux_version

  depends_on = [module.aks]
}

# Backup Module (Velero)
module "backup" {
  source = "../../modules/backup"

  resource_group_name      = azurerm_resource_group.main.name
  name_prefix              = "${var.name_prefix}-backup"
  aks_cluster_name         = module.aks.aks_name
  aks_resource_group_name = azurerm_resource_group.main.name
  subscription_id          = var.subscription_id
  tenant_id                = var.tenant_id
  velero_service_principal_id = var.velero_service_principal_id
  velero_service_principal_secret = var.velero_service_principal_secret
  velero_version           = var.velero_version
  schedule_enabled         = var.backup_enabled && var.velero_schedule_enabled
  schedule_cron            = var.velero_schedule_cron
  retention_days           = var.velero_retention_days
  snapshot_volumes         = var.velero_snapshot_volumes
  default_volumes_to_fs_backup = var.velero_default_volumes_to_fs_backup

  depends_on = [module.aks]
}
