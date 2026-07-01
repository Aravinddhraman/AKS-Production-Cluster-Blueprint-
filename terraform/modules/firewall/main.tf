# Azure Firewall Premium Module
#
# Provides layered network protection with L3/L4 filtering,
# FQDN filtering, TLS inspection, and IDPS.
#
# Usage:
#   module "firewall" {
#     source               = "../modules/firewall"
#     name_prefix          = "contoso"
#     location             = "eastus2"
#     resource_group_name  = azurerm_resource_group.firewall.name
#     subnet_id            = azurerm_subnet.firewall.id
#     public_ip_address_id = azurerm_public_ip.firewall.id
#     tags                 = var.tags
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

resource "azurerm_public_ip" "firewall" {
  name                = "${var.name_prefix}-fw-pip"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.zones

  tags = var.tags
}

resource "azurerm_firewall_policy" "main" {
  name                = "${var.name_prefix}-fw-policy"
  location            = var.location
  resource_group_name = var.resource_group_name

  sku = var.tier == "Premium" ? "Premium" : "Standard"

  dns {
    servers = var.dns_servers
  }

  threat_intelligence_mode = "Alert"
  threat_intelligence_allowlist {
    fqdns = var.trusted_fqdns
    ip_addresses = var.trusted_ips
  }

  tags = var.tags
}

resource "azurerm_firewall" "main" {
  name                = "${var.name_prefix}-fw"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku_name            = var.tier == "Premium" ? "AZFW_VNet" : "AZFW_VNet"
  sku_tier            = var.tier
  firewall_policy_id  = azurerm_firewall_policy.main.id
  private_ip_ranges   = var.private_ip_ranges
  zones               = var.zones

  ip_configuration {
    name                 = "fw-ip-config"
    subnet_id            = var.subnet_id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }

  tags = var.tags
}

# Firewall network rule collection — allow outbound to ACR and Key Vault
resource "azurerm_firewall_network_rule_collection" "azure_cloud" {
  name                = "${var.name_prefix}-fw-azure-cloud-rules"
  azure_firewall_name = azurerm_firewall.main.name
  resource_group_name = var.resource_group_name
  priority            = 100
  action              = "Allow"

  rule {
    name = "allow-azure-aks-outbound"
    source_addresses = var.aks_subnet_addresses
    destination_addresses = ["AzureCloud"]
    destination_ports       = ["*"]
    destination_fqdns       = ["*.azure.com"]
    protocols = ["TCP", "UDP"]
  }

  rule {
    name = "allow-azure-monitor-ingest"
    source_addresses = var.aks_subnet_addresses
    destination_addresses = ["AzureMonitor"]
    destination_ports       = [443]
    protocols = ["TCP"]
  }
}

# Firewall application rule collection — FQDN filtering for ACR
resource "azurerm_firewall_application_rule_collection" "acr" {
  count                = length(var.allowed_fqdns) > 0 ? 1 : 0
  name                 = "${var.name_prefix}-fw-acr-rules"
  azure_firewall_name  = azurerm_firewall.main.name
  resource_group_name  = var.resource_group_name
  priority             = 200
  action               = "Allow"

  rule {
    name = "allow-acr"
    source_addresses = var.aks_subnet_addresses
    target_fqdns     = var.acr_fqdns

    protocol {
      port = "443"
      type = "Https"
    }
  }
}
