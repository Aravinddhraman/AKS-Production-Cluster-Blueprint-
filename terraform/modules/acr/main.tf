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

# ─────────────────────────────────────────────────────────────────
# Azure Container Registry
# ─────────────────────────────────────────────────────────────────

resource "azurerm_container_registry" "main" {
  name                = var.acr_name
  resource_group_name = data.azurerm_resource_group.current.name
  location            = data.azurerm_resource_group.current.location
  sku                 = var.sku  # Premium for geo-replication + private endpoint

  # Security
  admin_enabled       = var.admin_enabled  # False for production (use Workload Identity)
  public_network_access_enabled = false  # Private endpoint only

  # Image retention
  retention_policy {
    enabled    = true
    days       = var.retention_days
  }

  # Trust policy for unsigned images (block unsigned if required)
  trust_policy {
    enabled = false
  }

  tags = var.tags
}

# Private endpoint for ACR
resource "azurerm_private_endpoint" "acr" {
  name                = "${azurerm_container_registry.main.name}-pe"
  resource_group_name = data.azurerm_resource_group.current.name
  location            = data.azurerm_resource_group.current.location
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "${azurerm_container_registry.main.name}-pe-conn"
    private_connection_resource_id = azurerm_container_registry.main.id
    is_manual_connection           = false
    subresource_names              = ["registry"]
  }

  tags = var.tags
}

# Private DNS zone link (auto-created by ACR PE)
# ACR private endpoint DNS zone is privatelink.azurecr.io

# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  type        = string
  description = "Existing resource group name"
}

variable "acr_name" {
  type        = string
  description = "ACR name (globally unique, lowercase, 5-50 chars)"
}

variable "sku" {
  type        = string
  description = "ACR SKU: Basic, Standard, or Premium"
  default     = "Premium"
}

variable "admin_enabled" {
  type        = bool
  description = "Enable admin user (disable for production)"
  default     = false
}

variable "retention_days" {
  type        = number
  description = "Untagged image retention in days"
  default     = 30
}

variable "private_endpoint_subnet_id" {
  type        = string
  description = "Subnet ID for ACR private endpoint"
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

output "acr_id" {
  value       = azurerm_container_registry.main.id
  description = "ACR resource ID"
}

output "acr_name" {
  value       = azurerm_container_registry.main.login_server
  description = "ACR login server (FQDN)"
}

output "acr_login_server" {
  value       = azurerm_container_registry.main.login_server
  description = "ACR login server name"
}

output "acr_principal_id" {
  value       = azurerm_container_registry.main.identity[0].principal_id
  description = "ACR managed identity principal ID (for pull permissions)"
}
