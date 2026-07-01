output "ddos_plan_id" {
  description = "DDoS Protection Plan resource ID."
  value       = azurerm_network_ddos_protection_plan.main.id
}

output "ddos_plan_name" {
  description = "DDoS Protection Plan name."
  value       = azurerm_network_ddos_protection_plan.main.name
}
