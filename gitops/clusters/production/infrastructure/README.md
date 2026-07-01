# Infrastructure Layer

This directory contains Kubernetes manifests for infrastructure components that are **not** managed by Terraform directly but deployed via FluxCD after the cluster is provisioned.

## Components

- **External Secrets Operator** - configuration for Azure Key Vault integration
- **cert-manager** - ClusterIssuers for Let's Encrypt
- **Ingress NGINX** - Ingress controller and classes

## Structure

```
infrastructure/
├── external-secrets/
│   ├── secretstore.yaml        # Azure Key Vault SecretStore
│   └── external-secrets.yaml  # ExternalSecret resources
├── cert-manager/
│   ├── issuers-staging.yaml
│   └── issuers-production.yaml
├── ingress-nginx/
│   ├── controller.yaml
│   └── ingressclasses.yaml
└── kustomization.yaml
```

**Note**: The actual installation of these components is handled by Terraform's `security`, `gitops`, and `monitoring` modules via Helm releases. The manifests here supplement those installations with CRDs and configuration.

## Deployment Order

FluxCD will apply these in order:
1. Kustomization (defines path and ordering)
2. All YAML files in alphabetical order within each subdirectory
