output "chaos_target_id" {
  description = "Chaos Studio target resource ID."
  value       = try(azurerm_chaos_studio_target.aks[0].id, null)
}

output "chaos_experiment_ids" {
  description = "Map of chaos experiment names to resource IDs."
  value       = {
    for k, v in merge(azurerm_chaos_studio_experiment.pod_kill, azurerm_chaos_studio_experiment.network_latency) :
    k => v.id if var.enable_experiments
  }
}
