variable "resource_group_name" {
  type        = string
  description = "Existing resource group name"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for all resource names"
  default     = "aks"
}

variable "location" {
  type        = string
  description = "Azure region"
  default     = "eastus"
}

variable "allowed_ingress_ports" {
  type        = list(string)
  default     = ["80", "443", "3000", "8080", "9090"]
}

variable "allowed_ingress_cidrs" {
  type        = string
  default     = "10.2.0.0/16"
}

variable "jumpbox_allowed_ips" {
  type        = string
  default     = "*"
}

variable "tags" {
  type    = map(string)
  default = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}
