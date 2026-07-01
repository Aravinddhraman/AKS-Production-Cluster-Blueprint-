# Azure Front Door Premium Module
#
# Provides global load balancing, WAF v2, CDN, and private link
# for enhanced security at the edge.
#
# Usage:
#   module "frontdoor" {
#     source              = "../modules/frontdoor"
#     name_prefix         = "contoso"
#     location            = "global"
#     resource_group_name = azurerm_resource_group.edge.name
#     backend_pool_fqdns  = ["aks-ingress.eastus2.cloudapp.azure.com"]
#     tags                = var.tags
#   }

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

resource "azurerm_front_door" "main" {
  name                = "${var.name_prefix}-fd"
  resource_group_name = var.resource_group_name
  location            = "global"

  backend_pool_load_balancing {
    name        = "${var.name_prefix}-fd-lb"
    sample_size = 4
    successful_samples_required = 2
  }

  backend_pool_health_probe {
    name                = "${var.name_prefix}-fd-hp"
    protocol            = "Https"
    interval_in_seconds = 30
  }

  dynamic "backend_pool" {
    for_each = var.backend_pool_fqdns

    content {
      name = "backend-${backend_pool.key}"
      address = backend_pool.value
      http_port = 80
      https_port = 443
      enabled   = true

      backend_http_settings {
        name     = "${var.name_prefix}-fd-https"
        protocol = "Https"
        port     = 443
      }

      health_probe_name = "${var.name_prefix}-fd-hp"
      load_balancing_name = "${var.name_prefix}-fd-lb"
    }
  }

  dynamic "routing_rule" {
    for_each = var.enable_waf ? [1] : []

    content {
      name               = "waf-rule"
      frontend_endpoints = [azurerm_front_door_frontend_endpoint.main[0].name]
      accepted_protocols = ["Https"]
      patterns_to_match  = ["/*"]
      enabled            = true

      forwarding_configuration {
        backend_pool_name = "backend-default"
      }

      waf_policy_link {
        waf_policy_id = "${azurerm_web_application_firewall_policy.main[0].id}"
      }
    }
  }

  dynamic "routing_rule" {
    for_each = var.enable_waf ? [] : [1]

    content {
      name               = "default-rule"
      frontend_endpoints = [azurerm_front_door_frontend_endpoint.main[0].name]
      accepted_protocols = ["Https"]
      patterns_to_match  = ["/*"]
      enabled            = true

      forwarding_configuration {
        backend_pool_name = "backend-default"
      }
    }
  }

  tags = var.tags
}

resource "azurerm_front_door_frontend_endpoint" "main" {
  count = var.enable_waf ? 1 : 1

  name                     = "${var.name_prefix}-fd-fe"
  front_door_id            = azurerm_front_door.main.id
  host_name                = "${var.name_prefix}-fd.azurefd.net"
  session_affinity_enabled = false
}

# WAF v2 policy — OWASP 3.2 rule set
resource "azurerm_web_application_firewall_policy" "main" {
  count               = var.enable_waf ? 1 : 0
  name                = "${var.name_prefix}-waf-policy"
  resource_group_name = var.resource_group_name
  location            = var.location

  custom_rules {
    name     = "BlockIP"
    priority = 1
    rule_type = "MatchRule"
    action   = "Block"

    match_conditions {
      match_variables {
        variable_name = "RemoteAddr"
      }
      operator           = "IPMatch"
      match_values       = var.waf_blocked_ips
      negation_condition = false
    }
  }

  managed_rules {
    dynamic "managed_rule_set" {
      for_each = toset(var.waf_rule_sets)

      content {
        type    = "OWASP"
        version = managed_rule_set.value
        rule_group_override {
          rule_group_name = "REQUEST-920-PROTOCOL-ENFORCEMENT"
          disabled_rules  = ["920421", "920460"]
        }
      }
    }
  }

  tags = var.tags
}
