terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
  }

  backend "azurerm" {
    resource_group_name  = "rg-terraform-state-eastus"
    storage_account_name = "stterraformstate"
    container_name       = "tfstate"
    key                  = "dev/terraform.tfstate"
  }
}

provider "azurerm" {
  features {}
}

# ─────────────────────────────────────────────────────────────────
# Locals
# ─────────────────────────────────────────────────────────────────

locals {
  environment  = var.environment
  location     = var.location
  name_prefix  = var.name_prefix

  common_tags = merge(var.tags, {
    environment = local.environment
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  })

  dns_prefix = "${local.name_prefix}-dns"
}

# ─────────────────────────────────────────────────────────────────
# Data Sources
# ─────────────────────────────────────────────────────────────────

data "azurerm_client_config" "current" {}

# ─────────────────────────────────────────────────────────────────
# Resource Group
# ─────────────────────────────────────────────────────────────────

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = local.location

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Networking Module
# ─────────────────────────────────────────────────────────────────

module "networking" {
  source = "../../modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  name_prefix         = local.name_prefix
  location            = local.location

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Key Vault Module
# ─────────────────────────────────────────────────────────────────

module "keyvault" {
  source = "../../modules/keyvault"

  location            = local.location
  name_prefix         = "${local.name_prefix}-kv"
  resource_group_name = azurerm_resource_group.main.name

  private_endpoint_subnet_id = module.networking.private_endpoints_subnet_id

  secrets = {
    "example-api-key" = "replace-with-actual-value"
  }

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Container Registry (inline for now; will be module per Prompt 5)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_container_registry" "main" {
  name                = "${local.name_prefix}acr"
  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  sku                 = "Standard"

  admin_enabled       = true
  public_network_access_enabled = true

  retention_policy {
    enabled = true
    days    = 7
  }

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# AKS Cluster
# ─────────────────────────────────────────────────────────────────

module "aks" {
  source = "../../modules/aks"

  location                            = local.location
  resource_group_name                 = azurerm_resource_group.main.name
  name_prefix                         = local.name_prefix
  dns_prefix                          = local.dns_prefix
  kubernetes_version                  = var.aks_kubernetes_version
  network_plugin                      = var.aks_network_plugin
  network_policy                      = var.aks_network_policy
  private_cluster_enabled             = var.aks_private_cluster_enabled
  pod_cidr                            = var.pod_cidr
  service_cidr                        = var.service_cidr
  subnet_ids                          = module.networking.subnet_ids
  default_node_pool_vm_size           = var.aks_default_node_pool_vm_size
  default_node_pool_availability_zones = var.aks_default_node_pool_availability_zones
  user_node_pool_vm_size              = var.aks_user_node_pool_vm_size
  user_node_pool_availability_zones   = var.aks_user_node_pool_availability_zones
  spot_node_pool_enabled              = var.aks_spot_node_pool_enabled
  spot_node_pool_vm_size              = var.aks_spot_node_pool_vm_size
  spot_node_pool_availability_zones   = var.aks_spot_node_pool_availability_zones
  # Optional features
  workload_identity_enabled = var.aks_workload_identity_enabled
  oidc_issuer_enabled       = var.aks_oidc_issuer_enabled
  enable_azure_policy       = var.aks_enable_azure_policy

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Workload Identity Module (references AKS + ACR + KV)
# ─────────────────────────────────────────────────────────────────

module "acr_identity" {
  source = "../../modules/identity"

  resource_group_name = azurerm_resource_group.main.name
  name_prefix         = local.name_prefix

  aks_cluster_name       = module.aks.cluster_name
  aks_resource_group_name = azurerm_resource_group.main.name

  namespace            = "default"
  service_account_name = "workload-sa"

  acr_resource_id = azurerm_container_registry.main.id
  key_vault_id    = module.keyvault.key_vault_id

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vnet_id" {
  value = module.networking.vnet_id
}

output "vnet_address_space" {
  value = module.networking.vnet_address_space
}

output "subnet_ids" {
  value = module.networking.subnet_ids
}

output "key_vault_name" {
  value = module.keyvault.key_vault_name
}

output "key_vault_uri" {
  value = module.keyvault.key_vault_uri
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "managed_identity_client_id" {
  value = module.acr_identity.managed_identity_client_id
}

output "aks_cluster_name" {
  value = module.aks.cluster_name
}

output "aks_cluster_id" {
  value = module.aks.cluster_id
}
