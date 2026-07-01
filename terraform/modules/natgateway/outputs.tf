output "nat_gateway_id" {
  description = "NAT Gateway resource ID."
  value       = azurerm_nat_gateway.main.id
}

output "nat_gateway_name" {
  description = "NAT Gateway name."
  value       = azurerm_nat_gateway.main.name
}
