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
# FluxCD Installation via Helm
# ─────────────────────────────────────────────────────────────────

resource "helm_release" "flux" {
  name             = "flux"
  namespace        = "flux-system"
  repository       = "https://fluxcd-community.github.io/helm-charts"
  chart            = "flux2"
  version          = var.flux_version
  create_namespace = true

  values = [
    yamlencode({
      controller = {
        replicas = 1
      }
      sourceController = {
        replicas = 1
      }
      notificationController = {
        replicas = 1
      }
      helm-controller = {
        replicas = 1
      }
      image = {
        repository = "fluxcd/flux"
        tag        = var.flux_version
      }
    })
  ]
}

# ─────────────────────────────────────────────────────────────────
# GitRepository - Infrastructure GitOps (terraform, helm charts)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "gitrepo_infrastructure" {
  manifest = {
    apiVersion = "source.toolkit.fluxcd.io/v1beta2"
    kind       = "GitRepository"
    metadata = {
      name      = "infrastructure"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      url      = var.gitops_repo_url
      ref = {
        branch = var.gitops_branch
      }
      secretRef = {
        name = "git-credentials"
      }
      ignore = var.gitops_ignore
    }
  }

  depends_on = [helm_release.flux]
}

# ─────────────────────────────────────────────────────────────────
# Kustomization - Infrastructure layer (networking, aks, etc.)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "kustomize_infrastructure" {
  manifest = {
    apiVersion = "kustomize.toolkit.fluxcd.io/v1beta2"
    kind       = "Kustomization"
    metadata = {
      name      = "infrastructure"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      path     = "./clusters/production/infrastructure"
      prune    = true
      sourceRef = {
        kind = "GitRepository"
        name = "infrastructure"
      }
      dependsOn = [
        {
          name = "infrastructure"
          kind = "GitRepository"
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.gitrepo_infrastructure]
}

# ─────────────────────────────────────────────────────────────────
# GitRepository - Applications (deployments, services)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "gitrepo_applications" {
  manifest = {
    apiVersion = "source.toolkit.fluxcd.io/v1beta2"
    kind       = "GitRepository"
    metadata = {
      name      = "applications"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      url      = var.gitops_repo_url
      ref = {
        branch = var.gitops_branch
      }
      secretRef = {
        name = "git-credentials"
      }
      ignore = var.gitops_ignore
    }
  }

  depends_on = [helm_release.flux]
}

# ─────────────────────────────────────────────────────────────────
# Kustomization - Applications layer (namespaces, base workloads)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "kustomize_applications" {
  manifest = {
    apiVersion = "kustomize.toolkit.fluxcd.io/v1beta2"
    kind       = "Kustomization"
    metadata = {
      name      = "applications"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      path     = "./clusters/production/applications"
      prune    = true
      sourceRef = {
        kind = "GitRepository"
        name = "applications"
      }
      dependsOn = [
        {
          name = "applications"
          kind = "GitRepository"
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.gitrepo_applications]
}

# ─────────────────────────────────────────────────────────────────
# GitRepository - Helm charts (internal charts)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "gitrepo_helm" {
  manifest = {
    apiVersion = "source.toolkit.fluxcd.io/v1beta2"
    kind       = "GitRepository"
    metadata = {
      name      = "helm-charts"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      url      = var.gitops_repo_url
      ref = {
        branch = var.gitops_branch
      }
      secretRef = {
        name = "git-credentials"
      }
      ignore = var.gitops_ignore
    }
  }

  depends_on = [helm_release.flux]
}

# ─────────────────────────────────────────────────────────────────
# Kustomization - Helm charts (installs custom charts from repo)
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "kustomize_helm" {
  manifest = {
    apiVersion = "kustomize.toolkit.fluxcd.io/v1beta2"
    kind       = "Kustomization"
    metadata = {
      name      = "helm-charts"
      namespace = "flux-system"
    }
    spec = {
      interval = "5m0s"
      path     = "./clusters/production/helm"
      prune    = true
      sourceRef = {
        kind = "GitRepository"
        name = "helm-charts"
      }
      dependsOn = [
        {
          name = "helm-charts"
          kind = "GitRepository"
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.gitrepo_helm]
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

variable "gitops_repo_url" {
  type        = string
  description = "Git repository URL for FluxCD"
}

variable "gitops_branch" {
  type        = string
  default     = "main"
  description = "Git branch to track"
}

variable "gitops_ignore" {
  type        = list(string)
  default     = [".git/**", "**/node_modules/**", "**/.terraform/**"]
  description = "Paths to ignore in GitRepository"
}

variable "flux_version" {
  type        = string
  default     = "2.2.0"
  description = "Flux Helm chart version"
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ─────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────

output "flux_namespace" {
  description = "Namespace where FluxCD is installed"
  value       = "flux-system"
}

output "gitrepo_infrastructure_name" {
  description = "Name of the infrastructure GitRepository"
  value       = kubernetes_manifest.gitrepo_infrastructure.manifest.metadata.name
}

output "gitrepo_applications_name" {
  description = "Name of the applications GitRepository"
  value       = kubernetes_manifest.gitrepo_applications.manifest.metadata.name
}

output "kustomize_infrastructure_name" {
  description = "Name of the infrastructure Kustomization"
  value       = kubernetes_manifest.kustomize_infrastructure.manifest.metadata.name
}

output "kustomize_applications_name" {
  description = "Name of the applications Kustomization"
  value       = kubernetes_manifest.kustomize_applications.manifest.metadata.name
}
