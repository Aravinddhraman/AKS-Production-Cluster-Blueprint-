# Private DNS Resolver Module
#
# Provides custom DNS forwarding for hybrid scenarios — forwards
# on-premises DNS queries through a private resolver endpoint.
#
# Usage:
#   module "private_dns_resolver" {
#     source               = "../modules/private-dns"
#     name_prefix          = "contoso"
#     location             = "eastus2"
#     resource_group_name  = azurerm_resource_group.network.name
#     vnet_id              = azurerm_virtual_network.main.id
#     inbound_subnet_id    = azurerm_subnet.dns_inbound.id
#     outbound_subnet_id   = azurerm_subnet.dns_outbound.id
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

# Private DNS Resolver instance
resource "azurerm_private_dns_resolver" "main" {
  name                = "${var.name_prefix}-dns-resolver"
  location            = var.location
  resource_group_name = var.resource_group_name
  virtual_network_id  = var.vnet_id

  tags = var.tags
}

# Inbound endpoint (for DNS queries from on-prem)
resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  name                    = "${var.name_prefix}-dns-inbound-ep"
  private_dns_resolver_id = azurerm_private_dns_resolver.main.id
  location                = var.location
  subnet_id               = var.inbound_subnet_id

  ip_configuration {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = var.inbound_subnet_id
  }
}

# Outbound endpoint (for forwarding to upstream DNS)
resource "azurerm_private_dns_resolver_outbound_endpoint" "main" {
  name                    = "${var.name_prefix}-dns-outbound-ep"
  private_dns_resolver_id = azurerm_private_dns_resolver.main.id
  location                = var.location
  subnet_id               = var.outbound_subnet_id

  ip_configuration {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = var.outbound_subnet_id
  }
}

# DNS forwarding ruleset — forward aks.internal to AKS cluster DNS
resource "azurerm_private_dns_resolver_dns_forwarding_ruleset" "main" {
  name                = "${var.name_prefix}-dns-forwarding"
  resource_group_name = var.resource_group_name
  location            = var.location

  depends_on = [azurerm_private_dns_resolver_outbound_endpoint.main]
}
