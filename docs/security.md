# Security

## Security Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        Azure Security Layers                         │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Layer 7: Policy as Code                                             │
│  ├── Azure Policy (built-in + custom)                               │
│  ├── Gatekeeper (OPA constraints)                                   │
│  └── ConstraintTemplates: K8sNoLatest, K8sReadOnlyRootFS, etc.     │
│                                                                     │
│  Layer 6: Identity & Access                                          │
│  ├── Workload Identity (OIDC federation)                            │
│  ├── Azure AD RBAC (cluster + Azure resources)                     │
│  └── No service account keys in pods                               │
│                                                                     │
│  Layer 5: Secrets Management                                         │
│  ├── Azure Key Vault (private endpoint, HSM-backed)                 │
│  ├── External Secrets Operator (sync → K8s Secret)                 │
│  └── 30-day automatic rotation (no pod restart required)            │
│                                                                     │
│  Layer 4: Image Security                                             │
│  ├── Trivy scan in CI (vulnerabilities + secrets)                  │
│  ├── SBOM generation                                                 │
│  └── Cosign image signing (supply chain verification)               │
│                                                                     │
│  Layer 3: Runtime Protection                                         │
│  ├── Microsoft Defender for Cloud                                   │
│  ├── AKS Runtime Protection                                          │
│  ├── File Integrity Monitoring                                       │
│  └── Container Vulnerability Assessment                              │
│                                                                     │
│  Layer 2: Network Boundaries                                         │
│  ├── Private cluster (API server: private endpoint only)            │
│  ├── Network Policies (Calico: default deny)                        │
│  ├── NSGs (subnet-level filtering)                                  │
│  └── Private endpoints for all PaaS services                        │
│                                                                     │
│  Layer 1: Perimeter                                                  │
│  ├── Azure Front Door (DDoS protection, WAF)                        │
│  ├── Application Gateway WAF v2 (OWASP rules)                       │
│  └── Azure DDoS Protection Standard                                 │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Workload Identity (OIDC Federation)

Eliminates service account keys entirely. Pods receive short-lived tokens via OIDC federation between Kubernetes service accounts and Azure AD:

```mermaid
graph LR
    SA[K8s Service Account]
    FI[Federated Identity<br/>Credential]
    MI[Azure Managed<br/>Identity]
    KV[Key Vault]
    ACR[ACR]

    SA -->|1. OIDC token| FI
    FI -->|2. Azure AD validates| MI
    MI -->|3. Get secrets| KV
    MI -->|4. Pull images| ACR

    style SA fill:#e1f5fe
    style MI fill:#fff3e0
```

```hcl
# terraform/modules/identity/main.tf

# User-assigned managed identity for the cluster
resource "azurerm_user_assigned_identity" "cluster" {
  name                = "${var.cluster_name}-identity"
  resource_group_name = var.resource_group_name
  location            = var.location
}

# Federated credential — links K8s SA to Azure MI
resource "azurerm_federated_identity_credential" "workload" {
  name                = "${var.cluster_name}-fic"
  resource_group_name = var.resource_group_name
  user_assigned_identity_id = azurerm_user_assigned_identity.cluster.id

  issuer    = azurerm_kubernetes_cluster.main.oidc_issuer_url
  subject   = "system:serviceaccount:${var.namespace}:${var.service_account_name}"
  audiences = ["api://AzureADTokenExchange"]
}

# Role assignments for the managed identity
resource "azurerm_role_assignment" "keyvault_secrets_user" {
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
  role_definition_name = "Key Vault Secrets User"
  scope                = azurerm_key_vault.main.id
}
```

**Key benefits:**
- Zero long-lived credentials (keys, tokens, certificates)
- Tokens expire in 1 hour, auto-refreshed by Kubelet
- Compliant with CIS Kubernetes Benchmark §5.4.1

## Azure Policy

Enforce organizational standards at the cluster level:

```hcl
# terraform/modules/security/main.tf

# Enable Azure Policy addon
resource "azurerm_kubernetes_cluster" "main" {
  azure_policy_enabled = true  # Enables Gatekeeper + Azure Policy integration
}

# Assign built-in policy: Run containers as non-root
resource "azurerm_policy_assignment" "run_as_non_root" {
  name                 = "Kubernetes clusters should not allow container privilege escalation"
  scope                = azurerm_kubernetes_cluster.main.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/... "
}

# Assign built-in policy: Use approved base images
resource "azurerm_policy_assignment" "approved_images" {
  name                 = "Kubernetes clusters should only use allowed base images"
  scope                = azurerm_kubernetes_cluster.main.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/..."
}
```

### Policy Enforcement Matrix

| Policy | Effect | Enforcement |
|--------|--------|-------------|
| Run as non-root | Deny | Pods with `runAsUser: 0` rejected |
| Read-only root filesystem | Deny | Pods with writable root FS rejected |
| No privileged containers | Deny | `privileged: true` blocked |
| No `latest` image tag | Deny | Pushes to `:latest` rejected |
| Resource limits required | Deny | Pods without limits.cpu/memory blocked |
| Approved registries only | Deny | Images from non-ACR registries blocked |
| Allowed capabilities only | Deny | Dangerous Linux capabilities (SYS_ADMIN, etc.) blocked |

## Gatekeeper Constraints

Custom OPA constraints for Kubernetes-native policy enforcement:

```yaml
# security/gatekeeper/constraints/k8srequiredlabels.yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: require-app-labels
spec:
  enforcementAction: deny
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment"]
  parameters:
    labels: ["app", "version", "team"]

---
# security/gatekeeper/constraints/k8snolatest.yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sNoLatest
metadata:
  name: no-latest-tag
spec:
  enforcementAction: deny
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  parameters:
    exemptImages: ["*/busybox:*", "*/pause:*"]

---
# security/gatekeeper/constraints/k8sreadonlyrootfs.yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sReadOnlyRootFS
metadata:
  name: readonly-root-fs
spec:
  enforcementAction: deny
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
```

## Secret Rotation

```mermaid
graph LR
    KV[Key Vault Secret]
    ESO[External Secrets<br/>Operator]
    K8S[K8s Secret]
    POD[Application Pod]
    RB[Rotation: every 30 days]

    KV -->|1. Pull secret| ESO
    ESO -->|2. Create/Update| K8S
    K8S -->|3. Mount as env/vol| POD
    RB -->|4. Auto-rotate| KV
    K8S -->|5. Atomic update| POD

    style KV fill:#fce4ec
    style RB fill:#e8f5e8
```

Key Vault secrets are rotated automatically every 30 days via Key Vault's built-in rotation feature. ESO syncs the new value to K8s Secrets without requiring pod restarts (Secrets are projected as volume mounts and update automatically).

## Key Vault Configuration

```hcl
# terraform/modules/keyvault/main.tf

resource "azurerm_key_vault" "main" {
  name                = "${var.name}-kv"
  location            = var.location
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"  # Use "premium" for HSM-backed keys

  # Security settings
  enable_rbac_authorization = true   # Use Azure RBAC, not Vault access policies
  soft_delete_retention_days = 90
  purge_protection_enabled   = true  # Prevent permanent deletion
  public_network_access_enabled = false  # Only private endpoint access

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# Private endpoint
resource "azurerm_private_endpoint" "kv" {
  name                = "${azurerm_key_vault.main.name}-pe"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = module.networking.private_endpoints_subnet_id

  private_service_connection {
    name                           = "kv-privatelink"
    private_connection_resource_id = azurerm_key_vault.main.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
  }
}
```

## Image Scanning Pipeline

```mermaid
graph LR
    PUSH[Developer Push]
    BUILD[Docker Build]
    TRIVY[Trivy Scan<br/>Vulnerabilities + Secrets]
    CHECK{Passes?}
    SBOM[Generate SBOM]
    SIGN[Cosign Sign]
    ACR[Push to ACR]
    FAIL[Block Build]
    ADMIT[Gatekeeper<br/>Admits Image]

    PUSH --> BUILD
    BUILD --> TRIVY
    TRIVY --> CHECK
    CHECK -->|Critical/High vulns| FAIL
    CHECK -->|Clean| SBOM
    SBOM --> SIGN
    SIGN --> ACR
    ACR --> ADMIT
    ADMIT -->|Valid signature| DEPLOY[Deploy to AKS]

    style TRIVY fill:#fce4ec
    style SIGN fill:#e8f5e8
    style ADMIT fill:#fff3e0
```

### CI Image Scan

```yaml
# .github/workflows/ci.yml (excerpt)
- name: Trivy vulnerability scan
  uses: aquasecurity/trivy-action@master
  with:
    image-ref: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
    format: 'sarif'
    severity: 'CRITICAL,HIGH'
    exit-code: '1'  # Fail the build on critical/high

- name: Generate SBOM
  uses: aquasecurity/trivy-action@master
  with:
    image-ref: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
    format: 'cyclonedx'
    output: 'sbom.xml'

- name: Sign image with Cosign
  run: cosign sign --yes ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
  env:
    COSIGN_PRIVATE_KEY: ${{ secrets.COSIGN_PRIVATE_KEY }}
```

### Gatekeeper Image Admission

```yaml
# security/gatekeeper/constraints/k8simagepolicy.yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sImagePolicy
metadata:
  name: require-signed-images
spec:
  enforcementAction: deny
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  parameters:
    images:
      - pattern: "*.azurecr.io/*"
      - exempt:
          - pattern: "*/busybox:*"
```

## Defender for Cloud

| Control | Purpose |
|---------|---------|
| AKS Runtime Protection | Detects threats in running containers (exec into pod, suspicious processes) |
| Container Vulnerability Assessment | Scans images in ACR for CVEs |
| Threat Detection Alerts | Real-time alerts for suspicious cluster activity |
| File Integrity Monitoring | Alerts on changes to /etc/passwd, /etc/shadow, etc. |
| Adaptive Network Controls | Machine learning-based NSG recommendations |

Enable via Terraform:

```hcl
resource "azurerm_security_center_subscription_pricing" "aks" {
  tier          = "Standard"
  resource_type = "Containers"
}
```

## Evidence

- `Azure/terraform/modules/identity/` — Workload Identity module scaffolded
- `Azure/terraform/modules/security/` — Azure Policy + Gatekeeper module scaffolded
- `Azure/security/gatekeeper/` — Constraint templates directory scaffolded
- `Azure/security/policies/` — Custom Azure Policy definitions directory scaffolded
