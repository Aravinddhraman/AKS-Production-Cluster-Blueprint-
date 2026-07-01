variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for Traffic Manager profiles."
  type        = string
}

variable "profiles" {
  description = "Map of Traffic Manager profiles to create."
  type = map(object({
    traffic_routing_method = string
    ttl                    = number
    relative_name          = string
    monitor_protocol       = string
    monitor_port           = number
    monitor_path           = string
    endpoints = map(object({
      target_resource_id = optional(string)
      target            = optional(string)
    }))
  }))
  default = {}
}

variable "tags" {
  description = "Common tags applied to Traffic Manager resources."
  type        = map(string)
  default     = {}
}
