output "cluster_id" {
  value       = azurerm_kubernetes_cluster.main.id
  description = "AKS cluster resource ID"
}

output "cluster_name" {
  value       = azurerm_kubernetes_cluster.main.name
  description = "AKS cluster name"
}

output "kube_config" {
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
  description = "Raw Kubernetes config"
}

output "kubelet_identity" {
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

output "oidc_issuer_url" {
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
  description = "OIDC issuer URL for Workload Identity"
}

output "private_fqdn" {
  value       = azurerm_kubernetes_cluster.main.private_fqdn
}

output "node_pools" {
  value = {
    system = {
      name       = "system"
      min_count  = var.system_node_min_count
      max_count  = var.system_node_max_count
      vm_size    = var.system_node_vm_size
    }
    user = {
      name       = "user"
      min_count  = var.user_node_min_count
      max_count  = var.user_node_max_count
      vm_size    = var.user_node_vm_size
    }
    spot = {
      name       = "spot"
      min_count  = var.spot_node_min_count
      max_count  = var.spot_node_max_count
      vm_size    = var.spot_node_vm_size
    }
  }
}

output "system_node_pool_id" {
  value       = azurerm_kubernetes_cluster.main.default_node_pool[0].id
}

output "user_node_pool_id" {
  value       = azurerm_kubernetes_cluster_node_pool.user.id
}

output "spot_node_pool_id" {
  value       = azurerm_kubernetes_cluster_node_pool.spot.id
}
