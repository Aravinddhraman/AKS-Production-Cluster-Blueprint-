variable "name_prefix" {
  description = "Shared prefix for secret names."
  type        = string
}

variable "key_vault_id" {
  description = "Key Vault resource ID."
  type        = string
}

variable "application_secrets" {
  description = "Map of application secrets to store in Key Vault."
  type = map(object({
    value                    = string
    type                     = optional(string, "generic")
    rotation_policy_enabled  = optional(bool, false)
  }))
  default = {}
}

variable "certificates" {
  description = "Map of certificates to store in Key Vault."
  type = map(object({
    certificate_pem_path = string
    common_name          = string
    validity_months      = number
    extended_key_usage   = optional(list(string), ["1.3.6.1.5.5.7.3.1"])
    version              = optional(string, "v1")
  }))
  default = {}
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
