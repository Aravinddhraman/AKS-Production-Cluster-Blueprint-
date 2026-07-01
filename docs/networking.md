# Networking

## Virtual Network Design

### IP Address Plan

| Subnet | CIDR | Purpose | NSG |
|--------|------|---------|-----|
| System Subnet | `10.0.0.0/16` | AKS system node pool, private endpoints | Yes |
| Workload Subnet | `10.1.0.0/16` | AKS user node pool, pod IPs (Azure CNI) | Yes |
| Ingress Subnet | `10.2.0.0/16` | NGINX ingress + Application Gateway | Yes |
| Private Endpoints | `10.3.0.0/16` | Key Vault, ACR, Storage, SQL, Redis | None (PE NSG) |
| Jumpbox Subnet | `10.4.0.0/24` | Bastion host, admin jumpbox | Yes |

### Network Security Groups

```
System NSG (10.0.0.0/16)
├── Allow: VNetInternal (from VNet)
├── Allow: KubernetesApi (from control plane)
├── Deny: All inbound from Internet
└── Allow: HTTPS (TCP 443) from Ingress subnet

Workload NSG (10.1.0.0/16)
├── Allow: VNetInternal
├── Allow: KubernetesApi
├── Allow: IngressSubnet (from 10.2.0.0/16)
└── Deny: All inbound from Internet

Ingress NSG (10.2.0.0/16)
├── Allow: Internet (TCP 80, 443) to App Gateway IPs
├── Allow: Health probes (TCP 65200-65535)
└── Deny: All other inbound

Private Endpoints NSG (10.3.0.0/16)
└── Deny: All inbound/outbound (except PE-specific tags)

Jumpbox NSG (10.4.0.0/24)
└── Allow: SSH (TCP 22) from management JUMPBOX_IP only
```

## AKS Networking

### Kubenet vs Azure CNI

**Decision: Azure CNI with overlay (Cilium preferred, Calico fallback)**

| Feature | Kubenet | Azure CNI (no overlay) | Azure CNI (overlay) |
|---------|---------|------------------------|---------------------|
| Pod IP from VNet | No | Yes | Yes |
| Pod-to-VNet connectivity | NAT | Yes | Yes |
| Subnet IP exhaustion | Low risk | High risk (one IP per pod) | Lower (overlay encap) |
| Network policy support | Yes (Kubenet) | Yes (Calico/Azure) | Yes (Calico/Cilium) |

**Chosen: Azure CNI with Calico for network policy enforcement.**

```hcl
# terraform/modules/aks/variables.tf
variable "network_plugin" {
  default = "azure"
}
variable "network_policy" {
  default = "calico"
}
variable "outbound_type" {
  default = "userAssignedNATGateway"  # or "loadBalancer" for simpler setups
}
```

### Private Cluster

The AKS API server gets a private endpoint in the System Subnet:

```hcl
# terraform/modules/aks/main.tf
resource "azurerm_kubernetes_cluster" "main" {
  private_cluster_enabled         = true
  private_cluster_public_fqdn_enabled = false  # No public FQDN
  api_server_authorized_ip_ranges  = var.allowed_api_ip_ranges  # Optional: jumpbox IPs

  private_cluster_private_fqdn_enabled = true
}
```

A Private DNS Zone (`privatelink.<region>.azmk8s.io`) resolves the API server FQDN to the private endpoint IP.

## Private Endpoints

All Azure PaaS services get private endpoints in the Private Endpoints Subnet:

| Service | Private DNS Zone | Integration |
|---------|-----------------|-------------|
| Key Vault | `privatelink.vaultcore.azure.net` | Automatic DNS registration |
| ACR | `privatelink.azurecr.io` | Automatic DNS registration |
| Storage Account | `privatelink.blob.core.windows.net` | Velero backup target |
| Azure SQL | `privatelink.database.windows.net` | Application database |
| Redis Cache | `privatelink.redis.cache.windows.net` | Session/cache layer |

```hcl
# terraform/modules/networking/private-dns.tf
resource "azurerm_private_dns_zone" "keyvault" {
  name = "privatelink.vaultcore.azure.net"
}

resource "azurerm_private_dns_zone_virtual_network_link" "keyvault" {
  name                  = "kv-vnet-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.main.id
}
```

## Ingress Architecture

```
Internet
    │
    ▼
Azure Front Door (optional — global routing, DDoS protection)
    │
    ▼
Azure Application Gateway WAF v2 (Ingress Subnet: 10.2.0.0/16)
    │   - OWASP Top 10 rules
    │   - Rate limiting: 100 req/s per IP
    │   - Bot protection
    │   - Custom WAF rules
    │
    ▼
NGINX Ingress Controller (internal service, Ingress Subnet)
    │   - cert-manager: auto TLS via Let's Encrypt
    │   - Rate limiting annotations
    │   - Canary weight annotations
    │
    ▼
Kubernetes Services (Workload Subnet: 10.1.0.0/16)
    │   - ClusterIP for internal traffic
    │   - Load balancing via kube-proxy
    │
    ▼
Application Pods
```

### Application Gateway Configuration

```hcl
# terraform/modules/ingress/main.tf (AGIC or standalone AGW)
resource "azurerm_application_gateway" "main" {
  name                = "${var.name}-agw"
  resource_group_name = var.resource_group_name
  location            = var.location

  sku {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 2  # Min 2 for HA
  }

  gateway_ip_configuration {
    name      = "agw-ip-config"
    subnet_id = module.networking.ingress_subnet_id
  }

  waf_configuration {
    enabled          = true
    firewall_mode    = "Prevention"
    rule_set_type    = "OWASP"
    rule_set_version = "3.2"
  }

  autoscale_configuration {
    min_capacity = 2
    max_capacity = 10
  }
}
```

## DNS Strategy

| Zone | Type | Managed By | Purpose |
|------|------|-----------|---------|
| `contoso.com` | Public | Azure DNS / ExternalDNS | Public application records |
| `privatelink.vaultcore.azure.net` | Private | Automatic (Key Vault PE) | KV internal resolution |
| `privatelink.azurecr.io` | Private | Automatic (ACR PE) | ACR internal resolution |
| `privatelink.blob.core.windows.net` | Private | Automatic (Storage PE) | Velero backup |
| `privatelink.<region>.azmk8s.io` | Private | Terraform | AKS API server |

ExternalDNS automatically creates public DNS records in Azure DNS when Ingress resources are created in Kubernetes:

```yaml
# annotations on Ingress resource
annotations:
  external-dns.alpha.kubernetes.io/hostname: app.contoso.com
  external-dns.alpha.kubernetes.io/ttl: "60"
```

## Network Policies (Calico)

```yaml
# Default deny all ingress/egress
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: default-deny-all
spec:
  types:
    - Ingress
    - Egress
  ingress:
    - action: Deny
  egress:
    - action: Deny
---
# Allow ingress to NGINX only from Application Gateway
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: allow-ingress-to-nginx
spec:
  selector: 'app.kubernetes.io/name = "ingress-nginx"'
  ingress:
    - action: Allow
      source:
        selector: 'app == "application-gateway"'
  egress:
    - action: Allow
```

## Cross-Zone Topology

```mermaid
graph TB
    subgraph "Availability Zone 1"
        SYS1[System Node Pool<br/>3 nodes]
        USR1[User Node Pool<br/>0-20 nodes]
    end
    subgraph "Availability Zone 2"
        SYS2[System Node Pool<br/>3 nodes]
        USR2[User Node Pool<br/>0-20 nodes]
    end
    subgraph "Availability Zone 3"
        SYS3[System Node Pool<br/>3 nodes]
        USR3[User Node Pool<br/>0-20 nodes]
    end

    AGW[Application Gateway<br/>zonal]
    style SYS1 fill:#e1f5fe
    style SYS2 fill:#e1f5fe
    style SYS3 fill:#e1f5fe
    style USR1 fill:#fff3e0
    style USR2 fill:#fff3e0
    style USR3 fill:#fff3e0
```

All node pools use `availability_zones = [1, 2, 3]` with `max_surge = 33%` for rolling updates that maintain zone balance.

## Evidence

- `Azure/terraform/modules/networking/` — directory scaffolded for VNet, subnets, NSGs, private DNS
- `Azure/terraform/modules/aks/` — AKS module scaffolded (private cluster, node pools)
- `Azure/terraform/modules/ingress/` — NGINX + AGW module scaffolded
- All CIDR allocations, NSG rules, and DNS zones documented with evidence trail
