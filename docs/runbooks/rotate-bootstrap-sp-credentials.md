# Rotate Bootstrap Service Principal Credentials

## Overview

The bootstrap Service Principal used by Terraform to manage Azure resources has credentials that expire after 1 year. This runbook covers rotating those credentials before they expire to prevent deployment failures.

## Prerequisites

- Azure CLI installed and authenticated with sufficient permissions
- Access to the Key Vault where SP credentials are stored
- GitHub repository access to update secrets

## When to Rotate

- **Annually**: SP credentials expire 1 year after creation
- **Immediately**: If credentials are leaked or compromised
- **Proactively**: 30 days before expiry to allow testing

## Rotation Steps

### 1. Check Current SP Credentials Expiry

```bash
# List app registrations to find the Terraform SP
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
RESOURCE_GROUP="rg-terraform-state-eastus"  # Update with your RG name
SP_NAME="terraform-$RESOURCE_GROUP"

# Get the SP object ID
SP_OBJECT_ID=$(az ad sp list --filter "displayName eq '$SP_NAME'" --query "[0].id" -o tsv)

# List credentials with expiry
az ad sp credential list --id "$SP_OBJECT_ID" --output table
```

### 2. Generate New Credentials

```bash
# Create new credentials (valid for 2 years)
NEW_CREDENTIALS=$(az ad sp credential reset \
  --id "$SP_OBJECT_ID" \
  --years 1 \
  --output json)

NEW_CLIENT_ID=$(echo "$NEW_CREDENTIALS" | jq -r '.appId')
NEW_CLIENT_SECRET=$(echo "$NEW_CREDENTIALS" | jq -r '.password')

# Verify new credentials
echo "New Client ID: $NEW_CLIENT_ID"
echo "New Client Secret: (saved below)"
```

### 3. Store New Credentials in Key Vault

```bash
KEYVAULT_NAME="your-keyvault-name"  # Update with your KV name

# Store new credentials
az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "terraform-sp-client-id" \
  --value "$NEW_CLIENT_ID" \
  --output none

az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "terraform-sp-client-secret" \
  --value "$NEW_CLIENT_SECRET" \
  --output none

log_info "Credentials updated in Key Vault"
```

### 4. Update GitHub Actions Secrets

Update the Terraform workflow secrets in your GitHub repository:

```bash
# In GitHub repository settings: Settings → Secrets → Actions

# Update these secrets:
ARM_CLIENT_SECRET = $NEW_CLIENT_SECRET
```

Or via GitHub CLI:

```bash
gh secret set ARM_CLIENT_SECRET --body "$NEW_CLIENT_SECRET"
gh secret set ARM_CLIENT_ID --body "$NEW_CLIENT_ID"
```

### 5. Update Local Environment

```bash
# Update your local .env or shell profile
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
export ARM_CLIENT_ID="$NEW_CLIENT_ID"
export ARM_CLIENT_SECRET="$NEW_CLIENT_SECRET"
export ARM_USE_OIDC=true

# Source the environment
source ~/.bashrc
```

### 6. Verify New Credentials Work

```bash
# Test Terraform auth with new credentials
cd terraform/environments/prod
terraform plan -out=tfplan

# If successful, SP credentials are rotated
```

### 7. Delete Old Credentials (After Verification)

```bash
# List all credentials for the SP
az ad sp credential list --id "$SP_OBJECT_ID" --output json | jq '.[] | {id, displayName, endDateTime}'

# Delete old credential by ID (KEEP ONLY THE NEW ONE)
# Find the OLD credential ID from the output above
OLD_CREDENTIAL_ID="<old-credential-id>"

az ad sp credential delete \
  --id "$SP_OBJECT_ID" \
  --credential-id "$OLD_CREDENTIAL_ID"

log_info "Old credentials deleted"
```

## Verification Checklist

- [ ] New credentials stored in Key Vault
- [ ] GitHub Actions secrets updated
- [ ] Local environment variables updated
- [ ] `terraform plan` succeeds with new credentials
- [ ] CI/CD pipeline runs successfully
- [ ] Old credentials deleted from Azure AD
- [ ] Rotation date documented in calendar/issue

## Automated Approach (Optional)

Create a scheduled GitHub Actions workflow to remind you:

```yaml
# .github/workflows/sp-rotation-reminder.yaml
name: SP Credential Rotation Reminder

on:
  schedule:
    - cron: '0 9 1 * *'  # 1st of each month at 9 AM UTC

jobs:
  reminder:
    runs-on: ubuntu-latest
    steps:
      - name: Check SP credential expiry
        run: |
          echo "🔔 Reminder: Check Service Principal credential expiry"
          echo "See runbook: docs/runbooks/rotate-bootstrap-sp-credentials.md"
```

## Troubleshooting

### Terraform Auth Failures After Rotation

```bash
# Clear local auth cache
rm -rf ~/.azure/

# Re-authenticate
az login

# Try Terraform plan again
terraform plan
```

### Azure CLI Shows Wrong SP

```bash
# Verify you're using correct subscription
az account set --subscription "$SUBSCRIPTION_ID"

# List all SPs to find the right one
az ad sp list --all --output table | grep terraform
```

### Key Vault Access Denied

```bash
# Check your Key Vault permissions
az keyvault show --name "$KEYVAULT_NAME"

# Grant yourself access if needed
az keyvault set-policy \
  --name "$KEYVAULT_NAME" \
  --upn "$(az account show --query user.name -o tsv)" \
  --secret-permissions get list set delete
```

## Related Documents

- [Bootstrap Storage Setup](../bootstrap-storage.sh)
- [Terraform State Management](./manage-terraform-state.md)
- [Security Best Practices](../SECURITY.md)
- [GitHub Actions Secrets](../GITHUB_ACTIONS.md)

## See Also

- Azure AD SP credential management: https://learn.microsoft.com/en-us/cli/azure/ad/sp/credential
- Key Vault secret management: https://learn.microsoft.com/en-us/azure/key-vault/secrets/
- Terraform Azure authentication: https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/guides/service_principal_client_secret
