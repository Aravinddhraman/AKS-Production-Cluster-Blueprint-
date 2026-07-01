variable "resource_group_name" {
  type        = string
  description = "Resource group name"
}

variable "aks_cluster_name" {
  type        = string
  description = "AKS cluster name"
}

variable "aks_resource_group_name" {
  type        = string
  description = "Resource group containing AKS"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource names"
}

variable "subscription_id" {
  type        = string
  description = "Azure subscription ID"
}

variable "tenant_id" {
  type        = string
  description = "Azure tenant ID"
}

variable "velero_service_principal_id" {
  type        = string
  description = "Service Principal client ID for Velero"
}

variable "velero_service_principal_secret" {
  type        = string
  sensitive   = true
  description = "Service Principal client secret for Velero"
}

variable "velero_credentials_file_content" {
  type        = string
  description = "Content of the credentials-velero file (alternative to SP)"
}

variable "velero_version" {
  type        = string
  default     = "5.2.0"
  description = "Velero Helm chart version"
}

variable "default_volumes_to_fs_backup" {
  type        = bool
  default     = true
  description = "Backup PersistentVolumes using Restic filesystem backup"
}

variable "log_level" {
  type        = string
  default     = "info"
  description = "Velero log level"
}

variable "schedule_enabled" {
  type        = bool
  default     = true
  description = "Enable automatic backup schedule"
}

variable "schedule_cron" {
  type        = string
  default     = "0 2 * * *"
  description = "Cron schedule for daily backups (UTC)"
}

variable "schedule" {
  type        = string
  default     = "0 2 * * *"
  description = "Schedule string for upstream daily backups"
}

variable "schedule_prometheus" {
  type        = string
  default     = "0 3 * * *"
  description = "Schedule for Prometheus backups"
}

variable "retention_days" {
  type        = number
  default     = 30
  description = "Backup retention period in days"
}

variable "snapshot_volumes" {
  type        = bool
  default     = false
  description = "Take volume snapshots (requires CSI driver)"
}

variable "included_namespaces" {
  type        = list(string)
  default     = ["*"]
  description = "Namespaces to include in backups"
}

variable "excluded_namespaces" {
  type        = list(string)
  default     = ["kube-system", "kube-public", "kube-node-lease", "velero"]
  description = "Namespaces to exclude from backups"
}

variable "included_resources" {
  type        = list(string)
  default     = ["*"]
  description = "Resources to include in backups"
}

variable "excluded_resources" {
  type        = list(string)
  default     = []
  description = "Resources to exclude from backups"
}

variable "node_selector" {
  type        = map(string)
  default     = {}
  description = "Node selector for Velero pods"
}

variable "affinity" {
  type        = any
  default     = null
  description = "Affinity rules for Velero pods"
}

variable "tolerations" {
  type        = list(any)
  default     = []
  description = "Tolerations for Velero pods"
}

variable "tags" {
  type    = map(string)
  default = {}
}
