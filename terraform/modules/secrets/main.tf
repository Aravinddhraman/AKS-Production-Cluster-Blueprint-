# Secrets Module
#
# Provides Key Vault secret management patterns: versioned secrets,
# rotation triggers, and structured secret handling for applications.
# Works with the keyvault module to add lifecycle patterns.
#
# Usage:
#   module "secrets" {
#     source              = "../modules/secrets"
#     name_prefix         = "contoso"
#     key_vault_id        = module.keyvault.key_vault_id
#     application_secrets = {
#       "db-connection-string" = {
#         value     = var.db_connection_string
#         rotation_policy_enabled = true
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

# Application secrets with optional rotation
resource "azurerm_key_vault_secret" "app" {
  for_each     = var.application_secrets
  name         = each.key
  value        = each.value.value
  key_vault_id = var.key_vault_id

  tags = merge(var.tags, {
    SecretType = each.value.type
    Rotation   = each.value.rotation_policy_enabled ? "enabled" : "manual"
  })
}

# Certificates for TLS
resource "azurerm_key_vault_certificate" "app" {
  for_each     = var.certificates
  name         = each.key
  key_vault_id = var.key_vault_id

  certificate {
    content = filebase64(each.value.certificate_pem_path)
  }

  certificate_policy {
    issuer_parameters {
      name = "Self"
    }
    key_properties {
      exportable = true
      key_size   = 2048
      key_type   = "RSA"
      reuse_key  = false
    }
    lifetime_actions {
      action {
        action_type = "AutoRenew"
      }
      trigger {
        lifetime_percentage = 80
      }
    }
    secret_properties {
      content_type = "application/x-pem-file"
    }
    x509_certificate_properties {
      extended_key_usage = each.value.extended_key_usage
      key_usage = [
        "digitalSignature",
        "keyEncipherment",
      ]
      subject {
        common_name = each.value.common_name
      }
      validity_in_months = each.value.validity_months
      version = each.value.version
    }
  }

  tags = var.tags
}
