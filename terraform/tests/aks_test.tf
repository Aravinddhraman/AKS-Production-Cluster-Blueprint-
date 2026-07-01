terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
  }
}

provider "azurerm" {
  features {}
  skip_provider_registration = true
}

# Test: AKS module creates cluster with private cluster enabled
run "aks_creates_private_cluster" {
  command = plan

  module {
    source = "../modules/aks"
  }

  variables {
    cluster_name           = "test-aks"
    location               = "eastus"
    resource_group_name    = "test-rg"
    dns_prefix             = "test-aks"
    system_subnet_id       = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/system"
    workload_subnet_id     = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/workload"
    workload_identity_id   = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test-identity"
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.private_cluster_enabled == true
    error_message = "AKS cluster must be private"
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.workload_identity_enabled == true
    error_message = "Workload Identity must be enabled"
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.oidc_issuer_enabled == true
    error_message = "OIDC issuer must be enabled for Workload Identity federation"
  }
}

# Test: AKS module configures multi-AZ node pools
run "aks_multi_az_configuration" {
  command = plan

  module {
    source = "../modules/aks"
  }

  variables {
    cluster_name           = "test-aks"
    location               = "eastus"
    resource_group_name    = "test-rg"
    dns_prefix             = "test-aks"
    system_subnet_id       = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/system"
    workload_subnet_id     = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/workload"
    workload_identity_id   = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test-identity"
    system_node_availability_zones = ["1", "2", "3"]
    user_node_availability_zones   = ["1", "2", "3"]
    spot_node_availability_zones   = ["1", "2", "3"]
  }

  assert {
    condition     = length(azurerm_kubernetes_cluster.main.default_node_pool[0].availability_zones) == 3
    error_message = "System node pool must span 3 availability zones"
  }

  assert {
    condition     = length(azurerm_kubernetes_cluster_node_pool.user.availability_zones) == 3
    error_message = "User node pool must span 3 availability zones"
  }

  assert {
    condition     = length(azurerm_kubernetes_cluster_node_pool.spot.availability_zones) == 3
    error_message = "Spot node pool must span 3 availability zones"
  }
}

# Test: AKS module enables required addons
run "aks_addons_enabled" {
  command = plan

  module {
    source = "../modules/aks"
  }

  variables {
    cluster_name           = "test-aks"
    location               = "eastus"
    resource_group_name    = "test-rg"
    dns_prefix             = "test-aks"
    system_subnet_id       = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/system"
    workload_subnet_id     = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.Network/virtualNetworks/test-vnet/subnets/workload"
    workload_identity_id   = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test-identity"
    enable_azure_policy    = true
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.azure_policy_enabled == true
    error_message = "Azure Policy addon must be enabled"
  }

  assert {
    condition     = azurerm_kubernetes_cluster.main.role_based_access_control_enabled == true
    error_message = "RBAC must be enabled"
  }
}
