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

# Test: Networking module creates required subnets and NSGs
run "networking_creates_subnets" {
  command = plan

  module {
    source = "../modules/networking"
  }

  variables {
    resource_group_name = "test-rg"
    name_prefix         = "test"
    location            = "eastus"
  }

  assert {
    condition     = azurerm_virtual_network.main[0].address_space != null
    error_message = "Virtual network address space must be defined"
  }

  assert {
    condition     = length(azurerm_subnet.system[0].address_prefixes) > 0
    error_message = "System subnet must have address prefixes"
  }
}

# Test: NSG rules are properly configured for system subnet
run "networking_nsg_rules" {
  command = plan

  module {
    source = "../modules/networking"
  }

  variables {
    resource_group_name = "test-rg"
    name_prefix         = "test"
    location            = "eastus"
  }

  assert {
    condition     = can(azurerm_network_security_group.system[0].name)
    error_message = "System NSG must be created"
  }
}
