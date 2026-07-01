terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0.0"
    }
  }
}

provider "azurerm" {
  features {}
}

# ─────────────────────────────────────────────────────────────────
# Kubernetes Cluster
# ─────────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster" "main" {
  name                = var.name_prefix
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version

  # Private cluster
  private_cluster_enabled            = var.private_cluster_enabled
  private_cluster_public_fqdn_enabled = false
  private_cluster_private_fqdn_enabled = true

  # API server access control
  dynamic "api_server_authorized_ip_ranges" {
    for_each = length(var.allowed_api_ip_ranges) > 0 ? [1] : []
    content {
      ip_ranges = var.allowed_api_ip_ranges
    }
  }

  # Default node pool (system)
  default_node_pool {
    name                = var.default_node_pool_name
    vm_size             = var.default_node_pool_vm_size
    vnet_subnet_id      = var.subnet_ids["system"]
    pod_subnet_id       = var.subnet_ids["workload"]
    availability_zones  = var.default_node_pool_availability_zones
    enable_host_encryption = true
    enable_node_public_ip  = false
    os_sku                = "Ubuntu"
    max_pods              = var.default_node_pool_max_pods

    os_disk_type = var.default_node_pool_os_disk_type
    os_disk_size_gb = var.default_node_pool_os_disk_size_gb

    enable_auto_scaling = var.default_node_pool_enable_auto_scaling
    min_count           = var.default_node_pool_min_count
    max_count           = var.default_node_pool_max_count

    node_labels = {
      "agentpool" = var.default_node_pool_name
    }
    node_taints = [
      "CriticalAddonsOnly=true:NoSchedule"
    ]
  }

  # Network profile — Azure CNI with Calico
  network_profile {
    network_plugin    = var.network_plugin
    network_policy    = var.network_policy
    dns_service_ip    = var.dns_service_ip
    docker_bridge_cidr = var.docker_bridge_cidr
    service_cidr      = var.service_cidr
    outbound_type     = "userAssignedNATGateway"
    load_balancer_sku = "standard"
  }

  # OIDC issuer for Workload Identity
  oidc_issuer_enabled       = var.oidc_issuer_enabled
  workload_identity_enabled = var.workload_identity_enabled

  # RBAC
  role_based_access_control_enabled = true
  azure_active_directory_role_based_access_control {
    managed                = true
    azure_rbac_enabled     = true
    admin_group_object_ids = var.aad_admin_group_ids
  }

  # Azure Policy
  azure_policy_enabled = var.enable_azure_policy

  # Identity: System-assigned always; User-assigned optionally
  identity {
    type = "SystemAssigned"
  }

  dynamic "identity" {
    for_each = var.workload_identity_id != "" ? [1] : []
    content {
      type = "UserAssigned"
      user_assigned_identity_id = var.workload_identity_id
    }
  }

  # Addons
  auto_scaler_profile {
    expander = "least-waste"
    max_graceful_termination_sec = 600
  }

  Microsoft_KeyVault {
    secrets {
      key_vault_id = var.key_vault_id
    }
  }

  # Optional: Log Analytics workspace for monitoring
  dynamic "oms_agent" {
    for_each = var.log_analytics_workspace_id != "" ? [1] : []
    content {
      log_analytics_workspace_id = var.log_analytics_workspace_id
    }
  }

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# User Node Pool (application workloads)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = var.user_node_pool_name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.user_node_pool_vm_size
  vnet_subnet_id        = var.subnet_ids["workload"]
  availability_zones    = var.user_node_pool_availability_zones
  mode                  = "User"

  os_sku               = "Ubuntu"
  max_pods             = var.user_node_pool_max_pods

  os_disk_type = var.user_node_pool_os_disk_type
  os_disk_size_gb = var.user_node_pool_os_disk_size_gb

  enable_auto_scaling = var.user_node_pool_enable_auto_scaling
  min_count           = var.user_node_pool_min_count
  max_count           = var.user_node_pool_max_count

  node_labels = {
    "agentpool" = var.user_node_pool_name
  }
  node_taints = []  # No taints; workloads schedule here

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Spot Node Pool (cost-optimized, interruptible)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster_node_pool" "spot" {
  count                  = var.spot_node_pool_enabled ? 1 : 0
  name                  = "spot"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.spot_node_pool_vm_size
  vnet_subnet_id        = var.subnet_ids["workload"]
  availability_zones    = var.spot_node_pool_availability_zones
  mode                  = "User"

  os_sku               = "Ubuntu"
  max_pods             = var.spot_node_pool_max_pods

  os_disk_type = var.spot_node_pool_os_disk_type
  os_disk_size_gb = var.spot_node_pool_os_disk_size_gb

  enable_auto_scaling = var.spot_node_pool_enable_auto_scaling
  min_count           = var.spot_node_pool_min_count
  max_count           = var.spot_node_pool_max_count

  # Spot-specific settings
  priority         = var.spot_node_pool_priority
  eviction_policy  = var.spot_node_pool_eviction_policy
  spot_max_price   = -1  # Pay up to regular price

  node_labels = {
    "agentpool"       = "spot"
    "kubernetes.azure.com/scalesetpriority" = var.spot_node_pool_priority
  }
  node_taints = [
    "kubernetes.azure.com/scalesetpriority=${var.spot_node_pool_priority}:NoSchedule"
  ]

  tags = merge(var.tags, {
    "pool-type" = "spot"
  })
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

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
  description = "Kubelet managed identity object ID"
}

output "oidc_issuer_url" {
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
  description = "OIDC issuer URL for Workload Identity"
}

output "private_fqdn" {
  value       = azurerm_kubernetes_cluster.main.private_fqdn
  description = "Private FQDN for API server"
}

output "node_pools" {
  value = {
    system = {
      name       = var.default_node_pool_name
      min_count  = var.default_node_pool_min_count
      max_count  = var.default_node_pool_max_count
      vm_size    = var.default_node_pool_vm_size
      availability_zones = var.default_node_pool_availability_zones
    }
    user = {
      name       = var.user_node_pool_name
      min_count  = var.user_node_pool_min_count
      max_count  = var.user_node_pool_max_count
      vm_size    = var.user_node_pool_vm_size
      availability_zones = var.user_node_pool_availability_zones
    }
    spot = var.spot_node_pool_enabled ? {
      name       = "spot"
      min_count  = var.spot_node_pool_min_count
      max_count  = var.spot_node_pool_max_count
      vm_size    = var.spot_node_pool_vm_size
      priority   = var.spot_node_pool_priority
      availability_zones = var.spot_node_pool_availability_zones
    } : null
  }
  description = "Node pool configurations"
}

output "system_node_pool_id" {
  value       = azurerm_kubernetes_cluster.main.default_node_pool[0].id
}

output "user_node_pool_id" {
  value       = azurerm_kubernetes_cluster_node_pool.user.id
}

output "spot_node_pool_id" {
  value       = var.spot_node_pool_enabled ? azurerm_kubernetes_cluster_node_pool.spot[0].id : null
}

output "managed_identity_client_id" {
  value       = azurerm_kubernetes_cluster.main.identity[0].client_id
  description = "Client ID of the AKS cluster's system-assigned managed identity"
}

output "managed_identity_object_id" {
  value       = azurerm_kubernetes_cluster.main.identity[0].principal_id
  description = "Object ID of the AKS cluster's system-assigned managed identity"
}
