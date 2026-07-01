variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "location" {
  description = "Azure region for the DDoS plan."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for the DDoS plan."
  type        = string
}

variable "vnet_id" {
  description = "VNet ID to associate the DDoS plan with."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
