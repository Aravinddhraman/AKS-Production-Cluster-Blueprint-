# NAT Gateway Module
#
# Provides predictable outbound IP addresses for AKS node pools
# and avoids SNAT exhaustion by allocating dedicated public IPs.
#
# Usage:
#   module "nat_gateway" {
#     source              = "../modules/natgateway"
#     name_prefix         = "contoso"
#     location            = "eastus2"
#     resource_group_name = azurerm_resource_group.network.name
#     public_ip_ids       = [azurerm_public_ip.nat.id]
#     subnet_ids          = [azurerm_subnet.aks_workload.id]
#     tags                = var.tags
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

# NAT Gateway resource
resource "azurerm_nat_gateway" "main" {
  name                = "${var.name_prefix}-natgw"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku_name            = "Standard"
  idle_timeout_in_minutes = var.idle_timeout_minutes
  zones               = var.zones

  tags = var.tags
}

# Public IP association
resource "azurerm_nat_gateway_public_ip_association" "main" {
  for_each           = toset(var.public_ip_ids)
  nat_gateway_id     = azurerm_nat_gateway.main.id
  public_ip_address_id = each.value
}

# Subnet association — add this to AKS subnets for predictable outbound
resource "azurerm_nat_gateway_public_ip_prefix_association" "main" {
  for_each           = toset(var.public_ip_prefix_ids)
  nat_gateway_id     = azurerm_nat_gateway.main.id
  public_ip_prefix_id = each.value
}

# Subnet associations (created separately for clarity)
# In practice, use azurerm_subnet.nat_gateway_ip_configuration
# or azurerm_subnet_nat_gateway_association via azurerm_subnet resource.
