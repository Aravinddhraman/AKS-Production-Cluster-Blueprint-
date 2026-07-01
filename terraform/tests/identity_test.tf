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

# Test: Identity module creates required managed identities
run "identity_creates_managed_identities" {
  command = plan

  module {
    source = "../modules/identity"
  }

  variables {
    resource_group_name      = "test-rg"
    name_prefix              = "test"
    aks_cluster_name         = "test-aks"
    aks_resource_group_name  = "test-rg"
    namespace                = "default"
    service_account_name     = "workload-sa"
    acr_resource_id          = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.ContainerRegistry/registries/testacr"
    key_vault_id             = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.KeyVault/vaults/test-kv"
  }

  assert {
    condition     = can(azurerm_user_assigned_identity.workload[0].name)
    error_message = "Workload managed identity must be created"
  }
}

# Test: Workload Identity federation is configured
run "identity_workload_identity_configured" {
  command = plan

  module {
    source = "../modules/identity"
  }

  variables {
    resource_group_name      = "test-rg"
    name_prefix              = "test"
    aks_cluster_name         = "test-aks"
    aks_resource_group_name  = "test-rg"
    namespace                = "default"
    service_account_name     = "workload-sa"
    acr_resource_id          = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.ContainerRegistry/registries/testacr"
    key_vault_id             = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.KeyVault/vaults/test-kv"
  }

  assert {
    condition     = can(azurerm_federated_identity_credential.workload[0].name)
    error_message = "Federated identity credential for Workload Identity must be created"
  }
}
