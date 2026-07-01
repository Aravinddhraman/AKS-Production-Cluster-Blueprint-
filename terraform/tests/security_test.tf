terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.12"
    }
  }
}

provider "azurerm" {
  features {}
  skip_provider_registration = true
}

# Test: Security module assigns Azure Policies
run "security_policies_assigned" {
  command = plan

  module {
    source = "../modules/security"
  }

  variables {
    resource_group_name     = "test-rg"
    aks_cluster_name        = "test-aks"
    aks_resource_group_name = "test-rg"
    log_analytics_workspace_id = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.OperationalInsights/workspaces/test-law"
  }

  assert {
    condition     = can(azurerm_policy_assignment.no_privileged_containers[0].name)
    error_message = "Azure Policy assignment for privileged containers must be created"
  }

  assert {
    condition     = can(azurerm_policy_assignment.no_latest_tag[0].name)
    error_message = "Azure Policy assignment for latest image tag must be created"
  }

  assert {
    condition     = can(azurerm_policy_assignment.require_resource_limits[0].name)
    error_message = "Azure Policy assignment for resource limits must be created"
  }
}

# Test: Gatekeeper is deployed via Helm
run "security_gatekeeper_deployed" {
  command = plan

  module {
    source = "../modules/security"
  }

  variables {
    resource_group_name     = "test-rg"
    aks_cluster_name        = "test-aks"
    aks_resource_group_name = "test-rg"
    log_analytics_workspace_id = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.OperationalInsights/workspaces/test-law"
    gatekeeper_version      = "3.16"
  }

  assert {
    condition     = helm_release.gatekeeper.name == "gatekeeper"
    error_message = "Gatekeeper Helm release must be deployed"
  }

  assert {
    condition     = helm_release.gatekeeper.namespace == "gatekeeper-system"
    error_message = "Gatekeeper must be deployed in gatekeeper-system namespace"
  }
}

# Test: Azure Policy IDs are valid (non-placeholder)
run "security_valid_policy_ids" {
  command = plan

  module {
    source = "../modules/security"
  }

  variables {
    resource_group_name     = "test-rg"
    aks_cluster_name        = "test-aks"
    aks_resource_group_name = "test-rg"
    log_analytics_workspace_id = "/subscriptions/test/resourceGroups/test-rg/providers/Microsoft.OperationalInsights/workspaces/test-law"
  }

  assert {
    condition     = !strcontains(azurerm_policy_assignment.no_privileged_containers.policy_definition_id, "...")
    error_message = "Policy ID must not contain placeholder (...)"
  }

  assert {
    condition     = !strcontains(azurerm_policy_assignment.no_latest_tag.policy_definition_id, "...")
    error_message = "Policy ID must not contain placeholder (...)"
  }

  assert {
    condition     = !strcontains(azurerm_policy_assignment.require_resource_limits.policy_definition_id, "...")
    error_message = "Policy ID must not contain placeholder (...)"
  }
}
