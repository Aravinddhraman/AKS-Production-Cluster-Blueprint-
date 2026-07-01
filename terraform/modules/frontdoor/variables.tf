variable "name_prefix" {
  description = "Shared prefix for all Front Door resource names."
  type        = string
}

variable "location" {
  description = "Azure location (usually 'global' for Front Door)."
  type        = string
  default     = "global"
}

variable "resource_group_name" {
  description = "Resource group name for Front Door."
  type        = string
}

variable "backend_pool_fqdns" {
  description = "Backend pool backend addresses (FQDNs)."
  type        = list(string)
}

variable "enable_waf" {
  description = "Enable WAF v2 policy with OWASP managed rules."
  type        = bool
  default     = true
}

variable "waf_rule_sets" {
  description = "OWASP rule set versions to deploy."
  type        = list(string)
  default     = ["3.2"]
}

variable "waf_blocked_ips" {
  description = "IP addresses to block via WAF custom rule."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags applied to Front Door resources."
  type        = map(string)
  default     = {}
}
