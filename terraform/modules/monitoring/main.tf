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

# ─────────────────────────────────────────────────────────────────
# Log Analytics Workspace
# ─────────────────────────────────────────────────────────────────

resource "azurerm_log_analytics_workspace" "workspace" {
  name                = "${var.name_prefix}-law"
  location            = var.resource_group_name != "" ? data.azurerm_resource_group.current.location : var.cluster_location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Azure Monitor for Containers (AKS monitoring solution)
# ─────────────────────────────────────────────────────────────────

resource "azurerm_monitor_data_collection_rule" "aks_container_insights" {
  name                = "${var.name_prefix}-dcr-aks"
  resource_group_name = var.resource_group_name
  location            = data.azurerm_resource_group.current.location

  destination {
    log_analytics {
      workspace_resource_id = azurerm_log_analytics_workspace.workspace.id
      name                  = "log-analytics-workspace"
    }
  }

  data_sources_endpoint {
    logs = azurerm_log_analytics_workspace.workspace.primary_shared_key
  }

  data_collection {
    dynamic "extension" {
      for_each = var.enable_prometheus ? [1] : []
      content {
        name = "ContainerInsights"
        extension_json = jsonencode({
          dataCollectionSettings = {
            interval = "1m"
          }
        })
      }
    }
  }

  tags = var.tags
}

# ─────────────────────────────────────────────────────────────────
# Helm Provider configuration for AKS cluster
# ─────────────────────────────────────────────────────────────────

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
# Prometheus Operator (kube-prometheus-stack)
# ─────────────────────────────────────────────────────────────────

resource "helm_release" "prometheus" {
  count       = var.enable_prometheus ? 1 : 0
  name        = "prometheus"
  repository  = "https://prometheus-community.github.io/helm-charts"
  chart       = "kube-prometheus-stack"
  namespace   = "monitoring"
  version     = "55.5.0" # Pin to stable version
  depends_on  = []

  values = [
    yamlencode({
      prometheus = {
        prometheusSpec = {
          replicas              = 1
          retention             = "30d"
          retentionSize         = "50GB"
          scrapeInterval        = "30s"
          evaluationInterval    = "30s"
          enableRemoteWriteReceiver = false
          storageSpec = {
            volumeClaimTemplate = {
              spec = {
                accessModes = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "50Gi"
                  }
                }
              }
            }
          }
          podMonitorSelectorNilUsesHelmValues = false
          probeSelectorNilUsesHelmValues    = false
          ruleSelectorNilUsesHelmValues     = false
          serviceMonitorSelectorNilUsesHelmValues = false
        }
      }

      grafana = {
        enabled = var.enable_grafana
        adminPassword = var.grafana_admin_password != "" ? var.grafana_admin_password : "prom-operator"
        defaultDashboardsEnabled = true
        defaultDashboardsTimezone = "UTC"
        persistence = {
          enabled = true
          size    = "10Gi"
          storageClassName = "default"
        }
        datasources = [
          {
            name = "Prometheus"
            type = "prometheus"
            access = "proxy"
            url = "http://prometheus-operated:9090"
            isDefault = true
            editable = true
          }
        ]
      }

      alertmanager = {
        alertmanagerSpec = {
          replicas = 1
          storage = {
            volumeClaimTemplate = {
              spec = {
                accessModes = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "10Gi"
                  }
                }
              }
            }
          }
        }
      }

      nodeExporter = {
        enabled = true
        hostNetwork = true
        rbac.create = true
        hostProcRoot = "/host/proc"
        hostSysRoot = "/host/sys"
        hostDevRoot = "/host/dev"
      }

      kubeStateMetrics = {
        enabled = true
      }

    })
  ]
}

# ─────────────────────────────────────────────────────────────────
# Custom PrometheusRule CRDs via Kubernetes provider
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "prometheus_rules" {
  count = var.enable_prometheus ? 1 : 0
  manifest = {
    apiVersion = "monitoring.coreos.com/v1"
    kind       = "PrometheusRule"
    metadata = {
      name      = "cluster-rules"
      namespace = "monitoring"
      labels = {
        prometheus = "kube-prometheus-stack"
        role       = "alert-rules"
      }
    }
    spec = {
      groups = [
        {
          name = "general"
          rules = [
            {
              alert = "HighPodCPU"
              expr  = "sum(rate(container_cpu_usage_seconds_total[5m])) by (pod) > 1"
              for   = "5m"
              labels = {
                severity = "warning"
              }
              annotations = {
                summary = "High CPU usage on pod {{ $labels.pod }}"
                description = "CPU usage is above 1 core for 5 minutes"
              }
            },
            {
              alert = "HighPodMemory"
              expr  = "sum(container_memory_usage_bytes) by (pod) > 1e9"
              for   = "5m"
              labels = {
                severity = "warning"
              }
              annotations = {
                summary = "High Memory usage on pod {{ $labels.pod }}"
                description = "Memory usage is above 1GB for 5 minutes"
              }
            },
            {
              alert = "NodeDiskPressure"
              expr  = "kube_node_status_condition{condition='DiskPressure',status='true'} == 1"
              for   = "5m"
              labels = {
                severity = "critical"
              }
              annotations = {
                summary = "Node {{ $labels.node }} has disk pressure"
              }
            },
            {
              alert = "NodeMemoryPressure"
              expr  = "kube_node_status_condition{condition='MemoryPressure',status='true'} == 1"
              for   = "5m"
              labels = {
                severity = "critical"
              }
              annotations = {
                summary = "Node {{ $labels.node }} has memory pressure"
              }
            },
            {
              alert = "APIDown"
              expr  = "up{job='kubernetes-apiservers'} == 0"
              for   = "2m"
              labels = {
                severity = "critical"
              }
              annotations = {
                summary = "Kubernetes API server is down on {{ $labels.instance }}"
              }
            },
            {
              alert = "CertificateExpiringSoon"
              expr  = "certmanager_certificate_expired_timestamp_seconds > 0"
              for   = "1h"
              labels = {
                severity = "critical"
              }
              annotations = {
                summary = "Certificate {{ $labels.certificate }} has expired"
              }
            },
            {
              alert = "IngressDown"
              expr  = "up{job='ingress-nginx'} == 0"
              for   = "2m"
              labels = {
                severity = "critical"
              }
              annotations = {
                summary = "NGINX Ingress controller is down"
              }
            }
          ]
        }
      ]
    }
  }

  depends_on = [helm_release.prometheus]
}

# ─────────────────────────────────────────────────────────────────
# Grafana Dashboards via kubernetes_provisioner (optional provisioning)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "grafana_dashboard_provisioning" {
  count = var.enable_grafana ? 1 : 0
  manifest = {
    apiVersion = "v1"
    kind       = "ConfigMap"
    metadata = {
      name      = "grafana-dashboards"
      namespace = "monitoring"
      labels = {
        grafana_dashboard = "1"
      }
    }
    data = {
      "cluster-overview.json" = jsonencode({
        annotations = { list = {} }
        editable    = false
        gnetId      = null
        graphTooltip = 0
        id          = null
        iteration   = 1682000400000
        panels      = []
        refresh     = "5s"
        schema      = 30
        style       = "dark"
        tags        = []
        templating  = { list = [] }
        time        = { from = "now-1h", to = "now" }
        timepicker  = { refresh_intervals = ["5s", "10s", "30s", "1m", "5m", "15m", "30m", "1h", "2h", "1d"] }
        timezone    = "browser"
        title       = "Cluster Overview"
        uid         = "cluster-overview"
        variables   = { list = [] }
        version     = 1
      })
    }
  }

  depends_on = [helm_release.prometheus]
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.workspace.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.workspace.name
}

output "log_analytics_workspace_primary_shared_key" {
  description = "Primary shared key for Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.workspace.primary_shared_key
  sensitive   = true
}

output "prometheus_release_name" {
  description = "Helm release name for Prometheus"
  value       = var.enable_prometheus ? helm_release.prometheus[0].name : null
}

output "prometheus_namespace" {
  description = "Kubernetes namespace where Prometheus is deployed"
  value       = var.enable_prometheus ? helm_release.prometheus[0].namespace : null
}

output "grafana_enabled" {
  description = "Whether Grafana is enabled"
  value       = var.enable_grafana
}

output "grafana_service_url" {
  description = "Grafana service URL (if using LoadBalancer or Ingress)"
  value       = var.enable_grafana ? "http://prometheus-grafana.monitoring.svc.cluster.local" : null
}
