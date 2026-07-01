output "resource_group_budget_ids" {
  description = "Map of resource group budget names to resource IDs."
  value       = { for k, v in azurerm_consumption_budget_resource_group.rg : k => v.id }
}

output "subscription_budget_id" {
  description = "Subscription-level budget resource ID."
  value       = try(azurerm_consumption_budget_subscription.subscription[0].id, null)
}
