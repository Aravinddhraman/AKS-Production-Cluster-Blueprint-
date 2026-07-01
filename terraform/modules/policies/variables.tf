variable "name_prefix" {
  description = "Shared prefix for policy names."
  type        = string
}

variable "location" {
  description = "Azure region for policy resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for policy resources."
  type        = string
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}

variable "allowed_locations" {
  description = "Allowed Azure regions for resources."
  type        = list(string)
  default     = ["eastus2", "westus2"]
}

variable "required_tags" {
  description = "Tags to enforce on all resources."
  type        = list(string)
  default     = ["environment", "owner", "cost-center"]
}

variable "allowed_vm_skus" {
  description = "Allowed VM SKUs (empty list means no restriction)."
  type        = list(string)
  default     = []
}

variable "exempt_resource_types" {
  description = "Resource types exempt from tag enforcement."
  type        = list(string)
  default = [
    "Microsoft.DevTestLab/labs",
    "Microsoft.CognitiveServices/accounts",
  ]
}
