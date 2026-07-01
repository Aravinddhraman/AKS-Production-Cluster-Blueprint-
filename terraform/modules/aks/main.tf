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
  name                = var.cluster_name
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version

  # Private cluster
  private_cluster_enabled            = true
  private_cluster_public_fqdn_enabled = false
  private_cluster_private_fqdn_enabled = true

  # Optional: restrict API server access to specific IPs (e.g. jumpbox)
  # api_server_authorized_ip_ranges = var.allowed_api_ip_ranges

  # Default node pool (system)
  default_node_pool {
    name                = "system"
    vm_size             = var.system_node_vm_size
    vnet_subnet_id      = var.system_subnet_id
    pod_subnet_id       = var.workload_subnet_id
    availability_zones = var.system_node_availability_zones
    enable_host_encryption = true
    enable_node_public_ip  = false
    os_sku                = "Ubuntu"
    max_pods              = 250

    enable_auto_scaling = true
    min_count           = var.system_node_min_count
    max_count           = var.system_node_max_count

    node_labels = {
      "agentpool" = "system"
    }
    node_taints = [
      "CriticalAddonsOnly=true:NoSchedule"
    ]
  }

  # Network profile — Azure CNI with Calico
  network_profile {
    network_plugin    = "azure"
    network_policy    = "calico"
    dns_service_ip    = var.dns_service_ip
    docker_bridge_cidr = var.docker_bridge_cidr
    service_cidr      = var.service_cidr
    outbound_type     = "userAssignedNATGateway"
    load_balancer_sku = "standard"
  }

  # OIDC issuer for Workload Identity
  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  # RBAC
  role_based_access_control_enabled = true
  azure_active_directory_role_based_access_control {
    managed                = true
    azure_rbac_enabled     = true
    admin_group_object_ids = var.aad_admin_group_ids
  }

  # Azure Policy
  azure_policy_enabled = var.enable_azure_policy

  # Identity
  identity {
    type         = "SystemAssigned, UserAssigned"
    identity_ids = [var.workload_identity_id]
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

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# User Node Pool (application workloads)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  name                  = "user"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.user_node_vm_size
  vnet_subnet_id        = var.workload_subnet_id
  availability_zones   = var.user_node_availability_zones
  mode                  = "User"

  os_sku               = "Ubuntu"
  max_pods             = 250

  enable_auto_scaling = true
  min_count           = var.user_node_min_count
  max_count           = var.user_node_max_count

  node_labels = {
    "agentpool" = "user"
  }
  node_taints = []  # No taints; workloads schedule here

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Spot Node Pool (cost-optimized, interruptible)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster_node_pool" "spot" {
  name                  = "spot"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.spot_node_vm_size
  vnet_subnet_id        = var.workload_subnet_id
  availability_zones   = var.spot_node_availability_zones
  mode                  = "User"

  os_sku               = "Ubuntu"
  max_pods             = 250

  enable_auto_scaling = true
  min_count           = var.spot_node_min_count
  max_count           = var.spot_node_max_count

  # Spot-specific settings
  priority         = "Spot"
  eviction_policy  = "Delete"
  spot_max_price   = -1  # Pay up to regular price

  node_labels = {
    "agentpool"       = "spot"
    "kubernetes.azure.com/scalesetpriority" = "spot"
  }
  node_taints = [
    "kubernetes.azure.com/scalesetpriority=spot:NoSchedule"
  ]

  tags = merge(var.tags, {
    "pool-type" = "spot"
  })
}

# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

variable "cluster_name" {
  type        = string
  description = "AKS cluster name"
}

variable "location" {
  type        = string
  description = "Azure region"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group name"
}

variable "dns_prefix" {
  type        = string
  description = "DNS prefix for the cluster"
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes version"
  default     = "1.30"
}

variable "system_subnet_id" {
  type        = string
  description = "System node pool subnet ID"
}

variable "workload_subnet_id" {
  type        = string
  description = "Workload node pool subnet ID"
}

variable "system_node_min_count" {
  type        = number
  description = "Minimum system node count"
  default     = 3
}

variable "system_node_max_count" {
  type        = number
  description = "Maximum system node count"
  default     = 5
}

variable "system_node_vm_size" {
  type        = string
  description = "System node VM size"
  default     = "Standard_D4s_v5"
}

variable "system_node_availability_zones" {
  type        = list(string)
  description = "Availability zones for system node pool"
  default     = ["1", "2", "3"]
}

variable "user_node_min_count" {
  type        = number
  description = "Minimum user node count"
  default     = 1
}

variable "user_node_max_count" {
  type        = number
  description = "Maximum user node count"
  default     = 20
}

variable "user_node_vm_size" {
  type        = string
  description = "User node VM size"
  default     = "Standard_D4s_v5"
}

variable "user_node_availability_zones" {
  type        = list(string)
  description = "Availability zones for user node pool"
  default     = ["1", "2", "3"]
}

variable "spot_node_min_count" {
  type        = number
  description = "Minimum spot node count"
  default     = 0
}

variable "spot_node_max_count" {
  type        = number
  description = "Maximum spot node count"
  default     = 50
}

variable "spot_node_vm_size" {
  type        = string
  description = "Spot node VM size"
  default     = "Standard_D4s_v5"
}

variable "spot_node_availability_zones" {
  type        = list(string)
  description = "Availability zones for spot node pool"
  default     = ["1", "2", "3"]
}

variable "dns_service_ip" {
  type        = string
  description = "DNS service IP for the cluster"
  default     = "10.0.0.10"
}

variable "docker_bridge_cidr" {
  type        = string
  description = "Docker bridge CIDR"
  default     = "172.17.0.1/16"
}

variable "service_cidr" {
  type        = string
  description = "Kubernetes service CIDR"
  default     = "10.240.0.0/16"
}

variable "aad_admin_group_ids" {
  type        = list(string)
  description = "Azure AD admin group IDs for cluster access"
  default     = []
}

variable "enable_azure_policy" {
  type        = bool
  description = "Enable Azure Policy addon"
  default     = true
}

variable "workload_identity_id" {
  type        = string
  description = "User-assigned managed identity ID for workload identity"
}

variable "key_vault_id" {
  type        = string
  description = "Key Vault ID for secrets provider CSI driver"
  default     = ""
}

variable "allowed_api_ip_ranges" {
  type        = list(string)
  description = "Allowed IP ranges for API server access (empty = private only)"
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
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
  description = "Kubernetes config for accessing the cluster"
}

output "kube_config_host" {
  value       = azurerm_kubernetes_cluster.main.kube_config[0].host
  description = "Kubernetes API server host"
}

output "kubelet_identity" {
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
  description = "Kubelet managed identity object ID"
}

output "oidc_issuer_url" {
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
  description = "OIDC issuer URL for Workload Identity federation"
}

output "private_fqdn" {
  value       = azurerm_kubernetes_cluster.main.private_fqdn
  description = "Private FQDN for API server"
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
      priority   = "Spot"
    }
  }
  description = "Node pool configurations"
}
