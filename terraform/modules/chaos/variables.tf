variable "name_prefix" {
  description = "Shared prefix for chaos resource names."
  type        = string
}

variable "location" {
  description = "Azure region for chaos resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for chaos experiments."
  type        = string
}

variable "aks_cluster_id" {
  description = "AKS cluster resource ID for chaos targeting."
  type        = string
  default     = ""
}

variable "aks_cluster_rg" {
  description = "Resource group name of the AKS cluster."
  type        = string
  default     = ""
}

variable "enable_experiments" {
  description = "Whether to create chaos experiments."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
