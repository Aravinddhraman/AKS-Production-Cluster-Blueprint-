terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0"
    }
  }
}

provider "azurerm" {
  features {}
}

# Resource Group for Terraform state infrastructure
resource "azurerm_resource_group" "tfstate" {
  name     = "rg-terraform-state-${var.location}"
  location = var.location

  tags = var.tags
}

# Storage account for Terraform remote state
resource "azurerm_storage_account" "tfstate" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "GRS"

  # Security
  allow_blob_public_access       = false
  enable_https_traffic_only      = true
  min_tls_version                = "TLS1_2"
  shared_access_key_enabled      = true

  # Data protection
  blob_versioning_enabled      = true
  container_delete_retention_policy_days = 30
  delete_retention_policy_days = 30

  tags = var.tags
}

# Blob container for tfstate files
resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_name  = azurerm_storage_account.tfstate.name
  container_access_type = "private"
}

# Key Vault for CI/CD secrets
resource "azurerm_key_vault" "tfstate" {
  name                = var.key_vault_name
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = var.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  enable_rbac_authorization   = true
  soft_delete_retention_days  = 90
  purge_protection_enabled    = true
  public_network_access_enabled = false

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# Private endpoint for Key Vault
resource "azurerm_private_endpoint" "kv" {
  name                = "${azurerm_key_vault.tfstate.name}-pe"
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "${azurerm_key_vault.tfstate.name}-pe-conn"
    private_connection_resource_id = azurerm_key_vault.tfstate.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
  }

  tags = var.tags
}

# Role assignment: Key Vault Administrator for current user
resource "azurerm_role_assignment" "kv_admin" {
  scope                = azurerm_key_vault.tfstate.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Service Principal for Terraform GitHub Actions
resource "azuread_service_principal" "tf" {
  display_name = "sp-terraform-${var.location}"
}

# Store SP secret in Key Vault
resource "azuread_application_password" "tf" {
  application_object_id = azuread_service_principal.tf.application_object_id
  end_date_relative     = "8760h"  # 1 year
}

resource "azurerm_key_vault_secret" "sp_secret" {
  name         = "sp-client-secret"
  value        = azuread_application_password.tf.value
  key_vault_id = azurerm_key_vault.tfstate.id
  tags         = var.tags
}

# Role assignment: Storage Blob Data Contributor on tfstate container
resource "azurerm_role_assignment" "sp_storage" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azuread_service_principal.tf.application_object_id
}

# Role assignment: Key Vault Secrets User (for SP to read secrets)
resource "azurerm_role_assignment" "sp_kv" {
  scope                = azurerm_key_vault.tfstate.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azuread_service_principal.tf.application_object_id
}

data "azurerm_client_config" "current" {}

variable "location" {
  type        = string
  description = "Azure region for resources"
  default     = "eastus"
}

variable "storage_account_name" {
  type        = string
  description = "Name of the storage account (must be globally unique, lowercase, 3-24 chars)"
}

variable "key_vault_name" {
  type        = string
  description = "Name of the Key Vault (globally unique, lowercase, 3-24 chars)"
}

variable "private_endpoint_subnet_id" {
  type        = string
  description = "Subnet ID for Key Vault private endpoint"
}

variable "tags" {
  type        = map(string)
  default     = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}

output "storage_account_name" {
  value = azurerm_storage_account.tfstate.name
}

output "container_name" {
  value = azurerm_storage_container.tfstate.name
}

output "tf_state_resource_group" {
  value = azurerm_resource_group.tfstate.name
}

output "sp_client_id" {
  value = azuread_service_principal.tf.application_id
}

output "sp_tenant_id" {
  value = data.azurerm_client_config.current.tenant_id
}

output "sp_client_secret" {
  value     = azuread_application_password.tf.value
  sensitive = true
}

output "key_vault_id" {
  value = azurerm_key_vault.tfstate.id
}
