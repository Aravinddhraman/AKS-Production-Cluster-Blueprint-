terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_resource_group" "current" {
  name = var.resource_group_name
}

data "azurerm_client_config" "current" {}

# ─────────────────────────────────────────────────────────────────
# Key Vault
# ─────────────────────────────────────────────────────────────────

resource "azurerm_key_vault" "main" {
  name                = var.key_vault_name
  resource_group_name = data.azurerm_resource_group.current.name
  location            = data.azurerm_resource_group.current.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.sku_name  # standard or premium (HSM-backed)

  # Security
  enable_rbac_authorization      = true  # Use Azure RBAC instead of Vault ACLs
  soft_delete_retention_days     = 90
  purge_protection_enabled       = true  # Prevents permanent deletion
  public_network_access_enabled  = false # Private endpoint only

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Private Endpoint for Key Vault
# ─────────────────────────────────────────────────────────────────

resource "azurerm_private_endpoint" "kv" {
  name                = "${azurerm_key_vault.main.name}-pe"
  resource_group_name = data.azurerm_resource_group.current.name
  location            = data.azurerm_resource_group.current.location
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "kv-privatelink"
    private_connection_resource_id = azurerm_key_vault.main.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
  }

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Secrets (placeholder — populated in environment-specific configs
#           or via CI/CD after initial provisioning)
# ─────────────────────────────────────────────────────────────────

# terraform-credentials: for GitHub Actions to run Terraform
resource "azurerm_key_vault_secret" "terraform_client_secret" {
  count        = var.terraform_sp_secret != "" ? 1 : 0
  name         = "terraform-sp-secret"
  value        = var.terraform_sp_secret
  key_vault_id = azurerm_key_vault.main.id

  tags = var.tags
}

# cosmos-connection-string: for application database access
resource "azurerm_key_vault_secret" "cosmos_connection_string" {
  count        = var.cosmos_connection_string != "" ? 1 : 0
  name         = "cosmos-connection-string"
  value        = var.cosmos_connection_string
  key_vault_id = azurerm_key_vault.main.id

  tags = var.tags
}

# redis-connection-string: for Redis cache access
resource "azurerm_key_vault_secret" "redis_connection_string" {
  count        = var.redis_connection_string != "" ? 1 : 0
  name         = "redis-connection-string"
  value        = var.redis_connection_string
  key_vault_id = azurerm_key_vault.main.id

  tags = var.tags
}

# cosign-private-key: for container image signing
resource "azurerm_key_vault_secret" "cosign_private_key" {
  count        = var.cosign_private_key != "" ? 1 : 0
  name         = "cosign-private-key"
  value        = var.cosign_private_key
  key_vault_id = azurerm_key_vault.main.id

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Access Policies (RBAC preferred; these for backward compat)
# ─────────────────────────────────────────────────────────────────

# Grant the deployer/identity read access to secrets
resource "azurerm_role_assignment" "kv_secrets_user" {
  count                = var.principal_id != "" ? 1 : 0
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.principal_id
}

# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  type        = string
  description = "Existing resource group name"
}

variable "key_vault_name" {
  type        = string
  description = "Key Vault name (globally unique, lowercase, 3-24 chars)"
}

variable "sku_name" {
  type        = string
  description = "Key Vault SKU: standard or premium (HSM-backed keys)"
  default     = "standard"
}

variable "private_endpoint_subnet_id" {
  type        = string
  description = "Subnet ID for Key Vault private endpoint"
}

variable "terraform_sp_secret" {
  type        = string
  default     = ""
  description = "Service principal secret for Terraform CI (optional)"
}

variable "cosmos_connection_string" {
  type        = string
  default     = ""
  description = "Cosmos DB connection string (optional)"
}

variable "redis_connection_string" {
  type        = string
  default     = ""
  description = "Redis connection string (optional)"
}

variable "cosign_private_key" {
  type        = string
  default     = ""
  description = "Cosign private key for image signing (optional)"
}

variable "principal_id" {
  type        = string
  default     = ""
  description = "Principal ID for RBAC key vault access (optional)"
}

variable "tags" {
  type    = map(string)
  default = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "key_vault_id" {
  value       = azurerm_key_vault.main.id
  description = "Key Vault resource ID"
}

output "key_vault_name" {
  value       = azurerm_key_vault.main.name
  description = "Key Vault name"
}

output "key_vault_uri" {
  value       = azurerm_key_vault.main.vault_uri
  description = "Key Vault URI"
}

output "key_vault_private_endpoint_id" {
  value       = azurerm_private_endpoint.kv.id
  description = "Key Vault private endpoint resource ID"
}
