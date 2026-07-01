# DDoS Protection Plan Module
#
# Provides standard-tier DDoS protection for public endpoints
# across the VNet, companion to the networking module.
#
# Usage:
#   module "ddos" {
#     source               = "../modules/ddos"
#     name_prefix          = "contoso"
#     location             = "eastus2"
#     resource_group_name  = azurerm_resource_group.network.name
#     vnet_id              = azurerm_virtual_network.main.id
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

resource "azurerm_network_ddos_protection_plan" "main" {
  name                = "${var.name_prefix}-ddos-plan"
  location            = var.location
  resource_group_name = var.resource_group_name

  tags = var.tags
}

# Associate the plan with the VNet
resource "azurerm_virtual_network_ddos_protection_association" "main" {
  count                = var.vnet_id != "" ? 1 : 0
  virtual_network_id   = var.vnet_id
  ddos_protection_plan_id = azurerm_network_ddos_protection_plan.main.id
}
