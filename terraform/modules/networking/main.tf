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
# Virtual Network
# ─────────────────────────────────────────────────────────────────

locals {
  vnet_name    = "${var.name_prefix}-vnet"
  vnet_cidr    = "10.0.0.0/8"
}

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name
  address_space       = [local.vnet_cidr]

  tags = merge(var.tags, {
    "subnet-ids" = ""
  })
}

# ─────────────────────────────────────────────────────────────────
# Subnets
# ─────────────────────────────────────────────────────────────────

# System Subnet — AKS system node pool, private endpoints
resource "azurerm_subnet" "system" {
  name                 = "${var.name_prefix}-subnet-system"
  resource_group_name  = data.azurerm_resource_group.current.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.0.0/16"]

  service_endpoints = [
    "Microsoft.Storage",
    "Microsoft.KeyVault",
    "Microsoft.ContainerRegistry",
  ]

  delegation {
    name = "aks-delegation"
    service_delegation {
      name    = "Microsoft.ContainerService/managedClusters"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
        "Microsoft.Network/virtualNetworks/subnets/join/action",
        "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
      ]
    }
  }
}

# Workload Subnet — AKS user node pool, pod IPs (Azure CNI)
resource "azurerm_subnet" "workload" {
  name                 = "${var.name_prefix}-subnet-workload"
  resource_group_name  = data.azurerm_resource_group.current.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.1.0.0/16"]

  service_endpoints = [
    "Microsoft.Storage",
    "Microsoft.KeyVault",
    "Microsoft.ContainerRegistry",
  ]

  delegation {
    name = "aks-delegation"
    service_delegation {
      name    = "Microsoft.ContainerService/managedClusters"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
        "Microsoft.Network/virtualNetworks/subnets/join/action",
        "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
      ]
    }
  }
}

# Ingress Subnet — NGINX ingress + Application Gateway
resource "azurerm_subnet" "ingress" {
  name                 = "${var.name_prefix}-subnet-ingress"
  resource_group_name  = data.azurerm_resource_group.current.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.2.0.0/16"]

  service_endpoints = ["Microsoft.Storage"]

  delegation {
    name = "appgw-delegation"
    service_delegation {
      name    = "Microsoft.Network/applicationGateways"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

# Private Endpoints Subnet — Key Vault, ACR, Storage, SQL
resource "azurerm_subnet" "private_endpoints" {
  name                 = "${var.name_prefix}-subnet-pe"
  resource_group_name  = data.azurerm_resource_group.current.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.3.0.0/16"]

  private_endpoint_network_policies_enabled = true

  service_endpoints = ["Microsoft.Storage"]
}

# Jumpbox Subnet — Bastion host
resource "azurerm_subnet" "jumpbox" {
  name                 = "${var.name_prefix}-subnet-jumpbox"
  resource_group_name  = data.azurerm_resource_group.current.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.4.0.0/24"]
}

# ─────────────────────────────────────────────────────────────────
# Network Security Groups
# ─────────────────────────────────────────────────────────────────

resource "azurerm_network_security_group" "system" {
  name                = "${var.name_prefix}-nsg-system"
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name

  security_rule {
    name                       = "Allow-VNet-Internal"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  security_rule {
    name                       = "Allow-Kubernetes-Api"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "AzureCloud"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["443", "9000"]
  }

  security_rule {
    name                       = "Allow-HTTPS"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "10.2.0.0/16"  # Ingress subnet
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["443"]
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  tags = var.tags
}

resource "azurerm_network_security_group" "workload" {
  name                = "${var.name_prefix}-nsg-workload"
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name

  security_rule {
    name                       = "Allow-VNet-Internal"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  security_rule {
    name                       = "Allow-Ingress"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "10.2.0.0/16"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = var.allowed_ingress_ports
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  tags = var.tags
}

resource "azurerm_network_security_group" "ingress" {
  name                = "${var.name_prefix}-nsg-ingress"
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name

  security_rule {
    name                       = "Allow-HTTPS-Inbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["443"]
  }

  security_rule {
    name                       = "Allow-HTTP-Redirect"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["80"]
  }

  security_rule {
    name                       = "Allow-AppGW-HealthProbe"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_address_prefix      = var.allowed_ingress_cidrs
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["65200-65535"]
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  tags = var.tags
}

resource "azurerm_network_security_group" "jumpbox" {
  name                = "${var.name_prefix}-nsg-jumpbox"
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name

  security_rule {
    name                       = "Allow-SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = var.jumpbox_allowed_ips
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["22"]
  }

  security_rule {
    name                       = "Allow-RDP"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = var.jumpbox_allowed_ips
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["3389"]
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# NSG ↔ Subnet Associations
# ─────────────────────────────────────────────────────────────────

resource "azurerm_subnet_network_security_group_association" "system" {
  subnet_id                 = azurerm_subnet.system.id
  network_security_group_id = azurerm_network_security_group.system.id
}

resource "azurerm_subnet_network_security_group_association" "workload" {
  subnet_id                 = azurerm_subnet.workload.id
  network_security_group_id = azurerm_network_security_group.workload.id
}

resource "azurerm_subnet_network_security_group_association" "ingress" {
  subnet_id                 = azurerm_subnet.ingress.id
  network_security_group_id = azurerm_network_security_group.ingress.id
}

resource "azurerm_subnet_network_security_group_association" "jumpbox" {
  subnet_id                 = azurerm_subnet.jumpbox.id
  network_security_group_id = azurerm_network_security_group.jumpbox.id
}

# ─────────────────────────────────────────────────────────────────
# Route Table
# ─────────────────────────────────────────────────────────────────

resource "azurerm_route_table" "main" {
  name                = "${var.name_prefix}-rt"
  location            = data.azurerm_resource_group.current.location
  resource_group_name = data.azurerm_resource_group.current.name

  route {
    name                   = "default-route"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "Internet"
  }

  tags = var.tags
}

resource "azurerm_subnet_route_table_association" "system" {
  subnet_id      = azurerm_subnet.system.id
  route_table_id = azurerm_route_table.main.id
}

resource "azurerm_subnet_route_table_association" "workload" {
  subnet_id      = azurerm_subnet.workload.id
  route_table_id = azurerm_route_table.main.id
}

# ─────────────────────────────────────────────────────────────────
# Private DNS Zones
# ─────────────────────────────────────────────────────────────────

resource "azurerm_private_dns_zone" "keyvault" {
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = data.azurerm_resource_group.current.name
}

resource "azurerm_private_dns_zone" "acr" {
  name                = "privatelink.azurecr.io"
  resource_group_name = data.azurerm_resource_group.current.name
}

resource "azurerm_private_dns_zone" "blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = data.azurerm_resource_group.current.name
}

resource "azurerm_private_dns_zone" "sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = data.azurerm_resource_group.current.name
}

# Link all DNS zones to the VNet
resource "azurerm_private_dns_zone_virtual_network_link" "keyvault" {
  name                  = "kv-vnet-link"
  resource_group_name   = data.azurerm_resource_group.current.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.main.id
}

resource "azurerm_private_dns_zone_virtual_network_link" "acr" {
  name                  = "acr-vnet-link"
  resource_group_name   = data.azurerm_resource_group.current.name
  private_dns_zone_name = azurerm_private_dns_zone.acr.name
  virtual_network_id    = azurerm_virtual_network.main.id
}

# ─────────────────────────────────────────────────────────────────
# Configuration Variables
# ─────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  type        = string
  description = "Existing resource group name"
}

variable "name_prefix" {
  type        = string
  description = "Prefix used for all resource names (typically environment: dev/staging/prod)"
  default     = "aks"
}

variable "location" {
  type        = string
  description = "Azure region"
  default     = "eastus"
}

variable "allowed_ingress_ports" {
  type        = list(string)
  description = "Ports allowed from ingress subnet to workload subnet"
  default     = ["80", "443", "3000", "8080", "9090"]
}

variable "allowed_ingress_cidrs" {
  type        = string
  description = "CIDRs allowed to reach app gateway health probe ports"
  default     = "10.2.0.0/16"
}

variable "jumpbox_allowed_ips" {
  type        = string
  description = "CIDRs allowed for SSH/RDP to jumpbox (set to your office/public IP)"
  default     = "*"
}

variable "tags" {
  type        = map(string)
  default     = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "vnet_id" {
  value       = azurerm_virtual_network.main.id
  description = "Virtual network ID"
}

output "vnet_name" {
  value       = azurerm_virtual_network.main.name
  description = "Virtual network name"
}

output "vnet_address_space" {
  value       = azurerm_virtual_network.main.address_space
  description = "VNet address space"
}

output "system_subnet_id" {
  value       = azurerm_subnet.system.id
  description = "System node pool subnet ID"
}

output "workload_subnet_id" {
  value       = azurerm_subnet.workload.id
  description = "Workload node pool subnet ID"
}

output "ingress_subnet_id" {
  value       = azurerm_subnet.ingress.id
  description = "Ingress subnet ID (NGINX + App Gateway)"
}

output "private_endpoints_subnet_id" {
  value       = azurerm_subnet.private_endpoints.id
  description = "Private endpoints subnet ID"
}

output "jumpbox_subnet_id" {
  value       = azurerm_subnet.jumpbox.id
  description = "Jumpbox subnet ID"
}

output "dns_zone_keyvault_id" {
  value       = azurerm_private_dns_zone.keyvault.id
  description = "Private DNS zone for Key Vault"
}

output "dns_zone_acr_id" {
  value       = azurerm_private_dns_zone.acr.id
  description = "Private DNS zone for ACR"
}

output "nsg_system_id" {
  value       = azurerm_network_security_group.system.id
  description = "System subnet NSG ID"
}

output "nsg_workload_id" {
  value       = azurerm_network_security_group.workload.id
  description = "Workload subnet NSG ID"
}

output "subnet_ids" {
  value = {
    system          = azurerm_subnet.system.id
    workload        = azurerm_subnet.workload.id
    ingress         = azurerm_subnet.ingress.id
    private_pe      = azurerm_subnet.private_endpoints.id
    jumpbox         = azurerm_subnet.jumpbox.id
  }
  description = "Map of subnet name → subnet ID"
}
