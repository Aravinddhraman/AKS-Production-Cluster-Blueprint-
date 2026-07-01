output "vnet_id" {
  description = "ID of the Virtual Network"
  value       = azurerm_virtual_network.vnet.id
}

output "vnet_name" {
  description = "Name of the Virtual Network"
  value       = azurerm_virtual_network.vnet.name
}

output "vnet_address_space" {
  description = "Address space of the Virtual Network"
  value       = azurerm_virtual_network.vnet.address_space
}

output "subnet_ids" {
  description = "Map of subnet names to their IDs"
  value = {
    system     = azurerm_subnet.system.id
    workload   = azurerm_subnet.workload.id
    ingress    = azurerm_subnet.ingress.id
    endpoints  = azurerm_subnet.endpoints.id
    jumpbox    = azurerm_subnet.jumpbox.id
  }
}

output "subnet_names" {
  description = "Map of subnet names"
  value = {
    system     = azurerm_subnet.system.name
    workload   = azurerm_subnet.workload.name
    ingress    = azurerm_subnet.ingress.name
    endpoints  = azurerm_subnet.endpoints.name
    jumpbox    = azurerm_subnet.jumpbox.name
  }
}

output "nsg_ids" {
  description = "Map of NSG names to their IDs"
  value = {
    system    = azurerm_network_security_group.system.id
    workload  = azurerm_network_security_group.workload.id
    ingress   = azurerm_network_security_group.ingress.id
    endpoints = azurerm_network_security_group.endpoints.id
  }
}

output "private_dns_zone_ids" {
  description = "Map of private DNS zone names to their IDs"
  value = {
    keyvault = azurerm_private_dns_zone.keyvault.id
    acr      = azurerm_private_dns_zone.acr.id
    blob     = azurerm_private_dns_zone.blob.id
    sql      = azurerm_private_dns_zone.sql.id
  }
}

output "route_table_id" {
  description = "ID of the route table"
  value       = azurerm_route_table.route_table.id
}
