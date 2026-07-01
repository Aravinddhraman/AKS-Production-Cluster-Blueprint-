terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.14.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.12"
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
# Azure Policy Assignments (built-in)
# ─────────────────────────────────────────────────────────────────

# Prevent privileged containers
# Built-in policy: "Kubernetes cluster containers should not run with a privileged security context"
resource "azurerm_policy_assignment" "no_privileged_containers" {
  name                 = "Deny-Privileged-Containers"
  scope                = data.azurerm_kubernetes_cluster.main.id
  policy_definition_id  = "/providers/Microsoft.Authorization/policyDefinitions/95edb821-ddaf-4404-9732-666045e056b4"
  description          = "Prevent privileged containers in AKS"
  enforcement_mode     = "Default"
}

# Prevent use of :latest image tag
# Built-in policy: "Kubernetes cluster containers should use allowed images only"
resource "azurerm_policy_assignment" "no_latest_tag" {
  name                 = "Deny-Latest-Image-Tag"
  scope                = data.azurerm_kubernetes_cluster.main.id
  policy_definition_id  = "/providers/Microsoft.Authorization/policyDefinitions/febd0533-da25-4d02-a272-6b2782301e91"
  description          = "Prevent use of :latest image tag"
  enforcement_mode     = "Default"
}

# Require resource limits
# Built-in policy: "Kubernetes cluster containers should have resource limits defined for CPU and memory"
resource "azurerm_policy_assignment" "require_resource_limits" {
  name                 = "Require-Resource-Limits"
  scope                = data.azurerm_kubernetes_cluster.main.id
  policy_definition_id  = "/providers/Microsoft.Authorization/policyDefinitions/e345eecc-fa47-480f-9e88-67dcc122b164"
  description          = "Require CPU and memory limits on containers"
  enforcement_mode     = "Default"
}

# ─────────────────────────────────────────────────────────────────
# Gatekeeper — Deploy via Helm
# ─────────────────────────────────────────────────────────────────

resource "helm_release" "gatekeeper" {
  name             = "gatekeeper"
  repository       = "https://open-policy-agent.github.io/gatekeeper/charts"
  chart            = "gatekeeper"
  namespace        = "gatekeeper-system"
  create_namespace = true
  version          = "3.16"  # Pin version

  values = [
    yamlencode({
      audit = {
        replicas = 1
        logLevel = "INFO"
      }
      controllerManager = {
        replicas = 1
        logLevel = "INFO"
      }
    })
  ]
}

# ─────────────────────────────────────────────────────────────────
# Gatekeeper ConstraintTemplates
# ─────────────────────────────────────────────────────────────────

resource "kubernetes_manifest" "gatekeeper_template_required_labels" {
  manifest = {
    apiVersion = "templates.gatekeeper.sh/v1beta1"
    kind       = "ConstraintTemplate"
    metadata = {
      name = "k8srequiredlabels"
      labels = {
        "app" = "gatekeeper"
      }
    }
    spec = {
      crd = {
        spec = {
          names = {
            kind = "K8sRequiredLabels"
          }
        }
      }
      targets = [
        {
          target = "admission.k8s.gatekeeper.sh"
          rego   = <<-EOT
            package k8srequiredlabels
            violation[{"msg": msg}] {
              provided := {label | input.review.object.metadata.labels[label]}
              required := {label | label := input.parameters.labels[_]}
              missing := required - provided
              count(missing) > 0
              msg := sprintf("Missing required labels: %v", [missing])
            }
          EOT
        }
      ]
    }
  }

  depends_on = [helm_release.gatekeeper]
}

resource "kubernetes_manifest" "gatekeeper_template_no_latest" {
  manifest = {
    apiVersion = "templates.gatekeeper.sh/v1beta1"
    kind       = "ConstraintTemplate"
    metadata = {
      name = "k8snolatest"
    }
    spec = {
      crd = {
        spec = {
          names = {
            kind = "K8sNoLatest"
          }
        }
      }
      targets = [
        {
          target = "admission.k8s.gatekeeper.sh"
          rego   = <<-EOT
            package k8snolatest
            violation[{"msg": msg}] {
              container := input.review.object.spec.containers[_]
              image := split(":", container.image)
              count(image) < 2
              msg := sprintf("Container %v uses :latest tag", [container.name])
            }
          EOT
        }
      ]
    }
  }

  depends_on = [helm_release.gatekeeper]
}

resource "kubernetes_manifest" "gatekeeper_template_readonly_rootfs" {
  manifest = {
    apiVersion = "templates.gatekeeper.sh/v1beta1"
    kind       = "ConstraintTemplate"
    metadata = {
      name = "k8sreadonlyrootfs"
    }
    spec = {
      crd = {
        spec = {
          names = {
            kind = "K8sReadOnlyRootFS"
          }
        }
      }
      targets = [
        {
          target = "admission.k8s.gatekeeper.sh"
          rego   = <<-EOT
            package k8sreadonlyrootfs
            violation[{"msg": msg}] {
              container := input.review.object.spec.containers[_]
              not container.readOnlyRootFilesystem == true
              msg := sprintf("Container %v does not have read-only root filesystem", [container.name])
            }
          EOT
        }
      ]
    }
  }

  depends_on = [helm_release.gatekeeper]
}

resource "kubernetes_manifest" "gatekeeper_constraint_required_labels" {
  manifest = {
    apiVersion = "constraints.gatekeeper.sh/v1beta1"
    kind       = "K8sRequiredLabels"
    metadata = {
      name = "require-app-labels"
    }
    spec = {
      enforcementAction = "deny"
      match = {
        kinds = [
          {
            apiGroups = ["apps"]
            kinds     = ["Deployment"]
          }
        ]
      }
      parameters = {
        labels = ["app", "version", "team"]
      }
    }
  }

  depends_on = [kubernetes_manifest.gatekeeper_template_required_labels]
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

variable "log_analytics_workspace_id" {
  type        = string
  description = "Log Analytics workspace ID"
}

variable "gatekeeper_version" {
  type        = string
  description = "Gatekeeper Helm chart version"
  default     = "3.16"
}

variable "tags" {
  type    = map(string)
  default = {
    environment = "production"
    managed_by  = "terraform"
    project     = "aks-production-blueprint"
  }
}
