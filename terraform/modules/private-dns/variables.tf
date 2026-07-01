variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "location" {
  description = "Azure region for the Private DNS Resolver."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for the DNS resolver."
  type        = string
}

variable "vnet_id" {
  description = "Virtual Network ID to deploy the resolver in."
  type        = string
}

variable "inbound_subnet_id" {
  description = "Subnet ID for the DNS inbound endpoint."
  type        = string
}

variable "outbound_subnet_id" {
  description = "Subnet ID for the DNS outbound endpoint."
  type        = string
}

variable "dns_forwarding_rules" {
  description = "List of DNS forwarding rulesets."
  type = list(object({
    name = string
    forwarding_rules = optional(list(object({
      domain_name = string
      ip_addresses = list(string)
    })))
  }))
  default = []
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
