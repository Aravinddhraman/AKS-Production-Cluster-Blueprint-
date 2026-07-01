variable "environment" {
  type        = string
  description = "Environment name"
  default     = "dev"
}

variable "location" {
  type        = string
  description = "Azure region"
  default     = "eastus"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource naming"
  default     = "aks-dev"
}

variable "tags" {
  type    = map(string)
  default = {}
}
