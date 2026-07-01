variable "resource_group_name" {
  type        = string
}

variable "aks_cluster_name" {
  type        = string
}

variable "aks_resource_group_name" {
  type        = string
}

variable "gitops_repository_url" {
  type        = string
  description = "GitOps repository URL (HTTPS or SSH)"
}

variable "gitops_branch" {
  type        = string
  default     = "main"
}

variable "flux_namespace" {
  type        = string
  default     = "flux-system"
}

variable "flux_version" {
  type        = string
  description = "FluxCD version"
  default     = "2.4.0"
}

variable "tags" {
  type    = map(string)
  default = {}
}
