# Chaos Engineering Module
#
# Provides Azure Chaos Studio experiment targets and experiments
# for validating resilience of AKS clusters and Azure resources.
#
# Usage:
#   module "chaos" {
#     source              = "../modules/chaos"
#     name_prefix         = "contoso"
#     location            = "eastus2"
#     resource_group_name = azurerm_resource_group.platform.name
#
#     aks_cluster_id = azurerm_kubernetes_cluster.main.id
#     aks_cluster_rg = "contoso-platform-rg"
#     tags           = var.tags
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

# ---------------------------------------------------------------------------
# Chaos Studio Capability
# ---------------------------------------------------------------------------

resource "azurerm_chaos_studio_capability" "aks_pod_kill" {
  count              = var.aks_cluster_id != "" ? 1 : 0
  target_resource_id = var.aks_cluster_id
  capability_type    = "ChaosMesh/KubernetesChaos/PodKill"

  depends_on = [azurerm_chaos_studio_target.aks]
}

# ---------------------------------------------------------------------------
# Chaos Studio Target (attaches chaos capability to AKS)
# ---------------------------------------------------------------------------

resource "azurerm_chaos_studio_target" "aks" {
  count              = var.aks_cluster_id != "" ? 1 : 0
  target_resource_id = var.aks_cluster_id
  capabilities {
    name    = "ChaosMesh/KubernetesChaos/PodKill"
    type    = "ChaosMesh/KubernetesChaos/PodKill"
  }
}

# ---------------------------------------------------------------------------
# Chaos Experiment — Pod Kill
# ---------------------------------------------------------------------------

resource "azurerm_chaos_studio_experiment" "pod_kill" {
  count              = var.enable_experiments ? 1 : 0
  name               = "${var.name_prefix}-chaos-pod-kill"
  location           = var.location
  resource_group_name = var.resource_group_name

  branch {
    name = "pod-kill-branch"
    actions {
      type = "continuous"
      kind = "continuous"
      duration = "PT10M"
      parameter {
        key   = "namespace"
        value = "default"
      }
      parameter {
        key   = "labelSelectors"
        value = "app=aks-app"
      }
      parameter {
        key   = "percentage"
        value = "50"
      }
      target {
        scope = var.aks_cluster_id
        name  = "aks-pod-kill"
      }
    }
  }

  tags = var.tags
}

# ---------------------------------------------------------------------------
# Chaos Experiment — Pod Network Latency
# ---------------------------------------------------------------------------

resource "azurerm_chaos_studio_experiment" "network_latency" {
  count              = var.enable_experiments ? 1 : 0
  name               = "${var.name_prefix}-chaos-net-latency"
  location           = var.location
  resource_group_name = var.resource_group_name

  branch {
    name = "network-delay-branch"
    actions {
      type            = "continuous"
      kind            = "continuous"
      duration         = "PT5M"
      parameter {
        key   = "namespace"
        value = "default"
      }
      parameter {
        key   = "latency"
        value = "2000"
      }
      parameter {
        key   = "jitter"
        value = "200"
      }
      target {
        scope = var.aks_cluster_id
        name  = "aks-net-latency"
      }
    }
  }

  tags = var.tags
}
