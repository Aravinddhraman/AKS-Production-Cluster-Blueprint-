# Traffic Manager Module
#
# Provides geo-based DNS routing for multi-region deployments.
# Routes traffic to the healthiest endpoint across regions.
#
# Usage:
#   module "traffic_manager" {
#     source               = "../modules/trafficmanager"
#     name_prefix          = "contoso"
#     resource_group_name  = azurerm_resource_group.network.name
#     profiles = {
#       "prod" = {
#         ttl             = 30
#         monitor_protocol = "HTTPS"
#         monitor_path     = "/healthz"
#         endpoints = {
#           "eastus2" = "aks-prod-eastus2.eastus2.cloudapp.azure.com"
#           "westus2" = "aks-prod-westus2.westus2.cloudapp.azure.com"
#         }
#       }
#     }
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

# Traffic Manager Profile
resource "azurerm_traffic_manager_profile" "main" {
  for_each = var.profiles

  name                = "${var.name_prefix}-tm-${each.key}"
  resource_group_name = var.resource_group_name
  traffic_routing_method = each.value.traffic_routing_method

  dns_config {
    ttl = each.value.ttl
    relative_name = each.value.relative_name
  }

  monitor_config {
    protocol = each.value.monitor_protocol
    port     = each.value.monitor_port
    path     = each.value.monitor_path
  }

  tags = var.tags
}

# Traffic Manager Endpoints
resource "azurerm_traffic_manager_azure_endpoint" "main" {
  for_each = {
    for profile_key, profile in var.profiles :
    for endpoint_key, endpoint in profile.endpoints :
    "${profile_key}-${endpoint_key}" => {
      profile_name = azurerm_traffic_manager_profile.main[profile_key].name
      resource_group_name = var.resource_group_name
      endpoint_key = endpoint_key
      target_resource_id = endpoint.target_resource_id != "" ? endpoint.target_resource_id : null
      target = endpoint.target_resource_id == "" ? endpoint.target : null
      profile_key = profile_key
    }
  }

  name                = "${each.value.profile_key}-${each.key}"
  profile_name        = each.value.profile_name
  resource_group_name = each.value.resource_group_name
  priority            = tonumber(split("-", each.key)[1]) + 1
  target              = each.value.target
  target_resource_id  = each.value.target_resource_id
}
