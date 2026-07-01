terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.12"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_resource_group" "current" {
  name = var.resource_group_name
}

data "azurerm_kubernetes_cluster" "main" {
  name                = var.aks_cluster_name
  resource_group_name = var.aks_resource_group_name
}

provider "kubernetes" {
  host                   = data.azurerm_kubernetes_cluster.main.kube_config[0].host
  client_certificate     = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].client_certificate)
  client_key             = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].client_key)
  cluster_ca_certificate = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].cluster_ca_certificate)
}

provider "helm" {
  kubernetes {
    host                   = data.azurerm_kubernetes_cluster.main.kube_config[0].host
    client_certificate     = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].client_certificate)
    client_key             = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].client_key)
    cluster_ca_certificate = base64decode(data.azurerm_kubernetes_cluster.main.kube_config[0].cluster_ca_certificate)
  }
}

# ─────────────────────────────────────────────────────────────────
# Storage Account for Velero backups
# ─────────────────────────────────────────────────────────────────

resource "azurerm_storage_account" "velero" {
  name                     = "${var.name_prefix}velero"
  resource_group_name      = var.resource_group_name
  location                 = data.azurerm_resource_group.current.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = false # Hierarchical namespace not required

  tags = var.tags
}

resource "azurerm_storage_container" "velero" {
  name                  = "velero"
  storage_account_name  = azurerm_storage_account.velero.name
  container_access_type = "private"
}

resource "azurerm_storage_blob" "velero_credentials" {
  name                   = "credentials-velero"
  storage_account_name   = azurerm_storage_account.velero.name
  storage_container_name = azurerm_storage_container.velero.name
  type                   = "Block"
  content                = var.velero_credentials_file_content
}

# ─────────────────────────────────────────────────────────────────
# Velero Helm Installation
# ─────────────────────────────────────────────────────────────────

resource "helm_release" "velero" {
  name             = "velero"
  namespace        = "velero"
  create_namespace = true
  repository       = "https://vmware-tanzu.github.io/helm-charts"
  chart            = "velero"
  version          = var.velero_version

  values = [
    yamlencode({
      configuration = {
        provider = "azblob"
        azblob = {
          subscriptionId     = var.subscription_id
          resourceGroup      = var.resource_group_name
          storageAccountName = azurerm_storage_account.velero.name
          storageAccountKey  = azurerm_storage_account.velero.primary_access_key
        }
        defaultVolumesToFsBackup = var.default_volumes_to_fs_backup
        logFormat                = "json"
        logLevel                 = var.log_level
        uploaderType             = "restic"
      }

      credentials = {
        existingSecret = ""
        secretContents = {
          cloud = <<-EOT
            [default]
            subscription_id = ${var.subscription_id}
            tenant_id       = ${var.tenant_id}
            service_account_principal_id = ${var.velero_service_principal_id}
            service_account_principal_secret = ${var.velero_service_principal_secret}
          EOT
        }
      }

      backupStorageLocation = {
        name = "default"
        config = {
          resourceGroup = var.resource_group_name
          storageAccount = azurerm_storage_account.velero.name
          accountKey     = azurerm_storage_account.velero.primary_access_key
        }
      }

      deployNodeAgent = true
      nodeAgent = {
        tolerations = [
          {
            key = "CriticalAddonsOnly"
            operator = "Exists"
          }
        ]
      }

      restic = {
        tolerations = [
          {
            key = "CriticalAddonsOnly"
            operator = "Exists"
          }
        ]
      }

      schedule = {
        enabled = var.schedule_enabled
        default = var.schedule
        prometheus = var.schedule_prometheus
      }

      resources = {
        requests = {
          memory = "300Mi"
          cpu    = "250m"
        }
        limits = {
          memory = "500Mi"
          cpu    = "500m"
        }
      }

      nodeSelector = var.node_selector

      affinity = var.affinity

      tolerations = var.tolerations
    })
  ]
}

# ─────────────────────────────────────────────────────────────────
# Backup Schedule via Schedule resource (upstream schedules)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "backup_schedule" {
  count = var.schedule_enabled ? 1 : 0
  manifest = {
    apiVersion = "velero.io/v1"
    kind       = "Schedule"
    metadata = {
      name      = "daily-backup"
      namespace = "velero"
    }
    spec = {
      schedule = var.schedule_cron
      template = {
        includedNamespaces      = var.included_namespaces
        excludedNamespaces      = var.excluded_namespaces
        includedResources       = var.included_resources
        excludedResources       = var.excluded_resources
        snapshotVolumes         = var.snapshot_volumes
        ttl                     = var.retention_days
        storageLocation         = "default"
        defaultVolumesToFsBackup = var.default_volumes_to_fs_backup
      }
    }
  }

  depends_on = [helm_release.velero]
}

# ─────────────────────────────────────────────────────────────────
# Variables
# ─────────────────────────────────────────────────────────────────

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

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "storage_account_name" {
  description = "Name of the storage account used for backups"
  value       = azurerm_storage_account.velero.name
}

output "storage_container_name" {
  description = "Name of the storage container"
  value       = azurerm_storage_container.velero.name
}

output "velero_namespace" {
  description = "Namespace where Velero is installed"
  value       = helm_release.velero.namespace
}

output "velero_version" {
  description = "Installed Velero version"
  value       = helm_release.velero.version
}

output "backup_schedule_name" {
  description = "Name of the backup schedule CR"
  value       = var.schedule_enabled ? kubernetes_manifest.backup_schedule[0].manifest.metadata.name : null
}
