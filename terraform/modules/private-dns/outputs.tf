output "dns_resolver_id" {
  description = "Private DNS Resolver resource ID."
  value       = azurerm_private_dns_resolver.main.id
}

output "dns_resolver_name" {
  description = "Private DNS Resolver name."
  value       = azurerm_private_dns_resolver.main.name
}

output "inbound_endpoint_id" {
  description = "DNS inbound endpoint resource ID."
  value       = azurerm_private_dns_resolver_inbound_endpoint.main.id
}

output "outbound_endpoint_id" {
  description = "DNS outbound endpoint resource ID."
  value       = azurerm_private_dns_resolver_outbound_endpoint.main.id
}

output "dns_forwarding_ruleset_id" {
  description = "DNS forwarding ruleset resource ID."
  value       = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
}
