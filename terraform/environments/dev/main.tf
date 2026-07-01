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
  environment  = "dev"
  location     = "eastus"
  name_prefix  = "aks-dev"

  common_tags = {
    environment = local.environment
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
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

  # Private endpoints subnet must exist before ACR + KV + AKS
  # (they will reference this subnet ID)

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Key Vault Module
# ─────────────────────────────────────────────────────────────────

module "keyvault" {
  source = "../../modules/keyvault"

  resource_group_name = azurerm_resource_group.main.name

  key_vault_name = "${local.name_prefix}-kv"

  private_endpoint_subnet_id = module.networking.private_endpoints_subnet_id

  secrets = {
    "example-api-key" = "replace-with-actual-value"
  }

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# ACR Module
# ─────────────────────────────────────────────────────────────────

module "container_registry" {
  source = "../../modules/acr"

  resource_group_name = azurerm_resource_group.main.name
  location            = local.location
  name_prefix         = local.name_prefix

  sku                 = "Standard"
  admin_enabled       = true  # Enable for dev; disable in prod
  public_network_access_enabled = true  # Allow public in dev

  private_endpoint_subnet_id = module.networking.private_endpoints_subnet_id

  retention_policy = {
    enabled = true
    days    = 7
  }

  tags = local.common_tags
}

# ─────────────────────────────────────────────────────────────────
# Workload Identity Module (references ACR + KV outputs)
# ─────────────────────────────────────────────────────────────────

module "acr_identity" {
  source = "../../modules/identity"

  resource_group_name = azurerm_resource_group.main.name

  name_prefix = local.name_prefix

  aks_cluster_name       = "aks-dev-cluster"  # Update after AKS provisioning
  aks_resource_group_name = azurerm_resource_group.main.name

  namespace            = "default"
  service_account_name = "workload-sa"

  acr_resource_id = module.container_registry.id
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
  value = module.container_registry.login_server
}

output "acr_id" {
  value = module.container_registry.id
}

output "managed_identity_client_id" {
  value = module.acr_identity.managed_identity_client_id
}
