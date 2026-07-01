terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_resource_group" "current" {
  name = var.resource_group_name
}

data "azurerm_kubernetes_cluster" "main" {
  name                = var.aks_cluster_name
  resource_group_name = var.aks_resource_group_name
}

# ─────────────────────────────────────────────────────────────────
# User-Assigned Managed Identity (for Workload Identity)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_user_assigned_identity" "workload" {
  name                = "${var.name_prefix}-workload-identity"
  resource_group_name = data.azurerm_resource_group.current.name
  location            = data.azurerm_resource_group.current.location

  tags = var.tags
}

# Federated Identity Credential — links K8s SA to Azure MI via OIDC
resource "azurerm_federated_identity_credential" "workload" {
  name                = "${var.name_prefix}-workload-fic"
  resource_group_name = data.azurerm_resource_group.current.name
  user_assigned_identity_id = azurerm_user_assigned_identity.workload.id

  issuer    = data.azurerm_kubernetes_cluster.main.oidc_issuer_url
  subject   = "system:serviceaccount:${var.namespace}:${var.service_account_name}"
  audiences = ["api://AzureADTokenExchange"]
}

# ─────────────────────────────────────────────────────────────────
# Role Assignments for Workload Identity
# ─────────────────────────────────────────────────────────────────

# Allow pulling images from ACR
resource "azurerm_role_assignment" "acr_pull" {
  count                = var.acr_resource_id != "" ? 1 : 0
  scope                = var.acr_resource_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
}

# Allow reading secrets from Key Vault
resource "azurerm_role_assignment" "kv_secrets_user" {
  count                = var.key_vault_id != "" ? 1 : 0
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
}

# Allow reading config from App Configuration (optional)
resource "azurerm_role_assignment" "appconfig_reader" {
  count                = var.app_config_id != "" ? 1 : 0
  scope                = var.app_config_id
  role_definition_name = "App Configuration Data Reader"
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
}

# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  type        = string
  description = "Resource group name"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource naming"
  default     = "aks"
}

variable "aks_cluster_name" {
  type        = string
  description = "AKS cluster name"
}

variable "aks_resource_group_name" {
  type        = string
  description = "Resource group containing the AKS cluster"
}

variable "namespace" {
  type        = string
  description = "Kubernetes namespace"
  default     = "default"
}

variable "service_account_name" {
  type        = string
  description = "Kubernetes service account name"
  default     = "workload-sa"
}

variable "acr_resource_id" {
  type        = string
  description = "ACR resource ID for AcrPull role assignment"
  default     = ""
}

variable "key_vault_id" {
  type        = string
  description = "Key Vault resource ID for Secrets User role assignment"
  default     = ""
}

variable "app_config_id" {
  type        = string
  description = "App Configuration resource ID (optional)"
  default     = ""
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

output "managed_identity_client_id" {
  value       = azurerm_user_assigned_identity.workload.client_id
  description = "Client ID of the workload managed identity"
}

output "managed_identity_principal_id" {
  value       = azurerm_user_assigned_identity.workload.principal_id
  description = "Principal ID of the workload managed identity"
}

output "federated_credential_id" {
  value       = azurerm_federated_identity_credential.workload.id
  description = "Federated identity credential resource ID"
}

output "managed_identity_name" {
  value       = azurerm_user_assigned_identity.workload.name
  description = "Name of the managed identity"
}
