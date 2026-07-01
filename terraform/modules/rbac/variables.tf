variable "role_assignments" {
  description = "Map of role assignment key to scope, role_definition_id, and principal_id."
  type = map(object({
    scope                          = string
    role_definition_id             = string
    principal_id                   = string
    skip_service_principal_aad_check = optional(bool, false)
  }))
  default = {}
}
