#!/usr/bin/env bash
# Bootstrap script to create Azure Storage account and Key Vault for Terraform remote state
# Usage: ./bootstrap-storage.sh -s <storage_account_name> -k <keyvault_name> -g <resource_group> -l <location>

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
  echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} $1"
}

# Default values
STORAGE_ACCOUNT=""
KEYVAULT_NAME=""
RESOURCE_GROUP=""
LOCATION="eastus2"
ENVIRONMENT="dev"
CONTAINER_NAME="tfstate"

usage() {
  cat <<EOF
Usage: $0 -s <storage_account_name> -k <keyvault_name> -g <resource_group> [-l <location>] [-e <environment>]

Creates the remote state infrastructure for Terraform:
  - Storage Account (with container for tfstate)
  - Key Vault (to store state encryption key)
  - Service Principal with contributor access

Required arguments:
  -s  Storage account name (must be globally unique, lowercase, 3-24 chars)
  -k  Key Vault name (must be globally unique, 3-24 chars)
  -g  Resource group name (will be created if not exists)

Optional arguments:
  -l  Azure location (default: eastus2)
  -e  Environment name (dev/staging/prod) for tagging (default: dev)

Example:
  $0 -s myprojectstate -k myprojectkv -g myproject-rg -l eastus2 -e dev

Notes:
  - Storage account name must be globally unique across Azure
  - Key Vault name must be globally unique
  - Requires Azure CLI to be logged in with appropriate permissions
  - The generated storage account key and SP credentials are stored in Key Vault
EOF
  exit 1
}

# Parse arguments
while getopts "s:k:g:l:e:h" opt; do
  case "$opt" in
    s) STORAGE_ACCOUNT=$OPTARG ;;
    k) KEYVAULT_NAME=$OPTARG ;;
    g) RESOURCE_GROUP=$OPTARG ;;
    l) LOCATION=$OPTARG ;;
    e) ENVIRONMENT=$OPTARG ;;
    h) usage ;;
    *) usage ;;
  esac
done

# Validate required arguments
if [[ -z "$STORAGE_ACCOUNT" || -z "$KEYVAULT_NAME" || -z "$RESOURCE_GROUP" ]]; then
  log_error "Missing required arguments"
  usage
fi

# Validate names
if ! [[ "$STORAGE_ACCOUNT" =~ ^[a-z0-9]{3,24}$ ]]; then
  log_error "Storage account name must be 3-24 lowercase alphanumeric characters"
  exit 1
fi

if ! [[ "$KEYVAULT_NAME" =~ ^[a-zA-Z0-9-]{3,24}$ ]]; then
  log_error "Key Vault name must be 3-24 alphanumeric characters or hyphens"
  exit 1
fi

# Check prerequisites
if ! command -v az &> /dev/null; then
  log_error "Azure CLI is not installed. Please install from: https://aka.ms/azure-cli"
  exit 1
fi

# Check login status
if ! az account show &> /dev/null; then
  log_error "Azure CLI is not logged in. Please run: az login"
  exit 1
fi

log_info "Starting bootstrap for storage and Key Vault..."
log_info "Storage Account: $STORAGE_ACCOUNT"
log_info "Key Vault: $KEYVAULT_NAME"
log_info "Resource Group: $RESOURCE_GROUP"
log_info "Location: $LOCATION"
log_info "Environment: $ENVIRONMENT"

# Create resource group if it doesn't exist
log_info "Creating resource group..."
az group create \
  --name "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --tags "Environment=$ENVIRONMENT" "ManagedBy=Terraform" "Project=aks-production-blueprint" \
  --output none

# Create storage account
log_info "Creating storage account..."
az storage account create \
  --name "$STORAGE_ACCOUNT" \
  --resource-group "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --sku Standard_LRS \
  --encryption-services blob \
  --https-only true \
  --allow-blob-public-access false \
  --min-tls-version TLS1_2 \
  --tags "Environment=$ENVIRONMENT" "ManagedBy=Terraform" "Project=aks-production-blueprint" \
  --output none

# Get storage account key
log_info "Retrieving storage account key..."
STORAGE_KEY=$(az storage account keys list \
  --resource-group "$RESOURCE_GROUP" \
  --account-name "$STORAGE_ACCOUNT" \
  --query "[0].value" \
  --output tsv)

# Create storage container
log_info "Creating tfstate container..."
az storage container create \
  --account-name "$STORAGE_ACCOUNT" \
  --account-key "$STORAGE_KEY" \
  --name "$CONTAINER_NAME" \
  --public-access off \
  --output none

# Create Key Vault
log_info "Creating Key Vault..."
az keyvault create \
  --name "$KEYVAULT_NAME" \
  --resource-group "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --sku standard \
  --enabled-for-template-deployment true \
  --enabled-for-deployment false \
  --enabled-for-disk-encryption false \
  --soft-delete-retention-days 90 \
  --purge-protection-enabled true \
  --enable-rbac-authorization true \
  --tags "Environment=$ENVIRONMENT" "ManagedBy=Terraform" "Project=aks-production-blueprint" \
  --output none

# Get Key Vault resource ID
KEYVAULT_ID=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --resource-group "$RESOURCE_GROUP" \
  --query "id" \
  --output tsv)

# Store storage account key in Key Vault
log_info "Storing storage account key in Key Vault..."
az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "terraform-storage-key" \
  --value "$STORAGE_KEY" \
  --content-type "text/plain" \
  --output none

# Create Service Principal for Terraform
# NOTE: SP credentials expire after 1 year. Set calendar reminder to rotate before expiry.
# See runbook: docs/runbooks/rotate-bootstrap-sp-credentials.md
log_info "Creating Service Principal for Terraform..."
SP_JSON=$(az ad sp create-for-rbac \
  --name "http://terraform-$RESOURCE_GROUP" \
  --skip-assignment \
  --years 1 \
  --output json)

SP_APP_ID=$(echo "$SP_JSON" | jq -r '.appId')
SP_PASSWORD=$(echo "$SP_JSON" | jq -r '.password')
SP_OBJECT_ID=$(echo "$SP_JSON" | jq -r '.objectId')

# Store SP credentials in Key Vault
log_info "Storing Service Principal credentials in Key Vault..."
az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "terraform-sp-client-id" \
  --value "$SP_APP_ID" \
  --content-type "text/plain" \
  --output none

az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "terraform-sp-client-secret" \
  --value "$SP_PASSWORD" \
  --content-type "text/plain" \
  --output none

# Grant Storage Blob Data Contributor to SP on storage account
log_info "Granting Storage Blob Data Contributor role..."
az role assignment create \
  --assignee "$SP_OBJECT_ID" \
  --role "Storage Blob Data Contributor" \
  --scope "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Storage/storageAccounts/$STORAGE_ACCOUNT" \
  --output none

# Grant Key Vault Secrets User role to SP
log_info "Granting Key Vault Secrets User role..."
az keyvault role assignment create \
  --vault-name "$KEYVAULT_NAME" \
  --assignee "$SP_OBJECT_ID" \
  --role "Key Vault Secrets User" \
  --output none

# Output connection info
cat <<EOF

${GREEN}✓ Bootstrap complete!${NC}

Remote state infrastructure created:

  Resource Group:   $RESOURCE_GROUP
  Storage Account:  $STORAGE_ACCOUNT
  Storage Key:      $(az keyvault secret show --vault-name "$KEYVAULT_NAME" --name "terraform-storage-key" --query value -o tsv)
  Key Vault:        $KEYVAULT_NAME
  Key Vault URI:    https://$KEYVAULT_NAME.vault.azure.net/
  Service Principal: 
    - App ID:       $SP_APP_ID
    - Object ID:    $SP_OBJECT_ID
    - Secret:       [stored in Key Vault as "terraform-sp-client-secret"]

Add these to your Terraform backend configuration (terraform/environments/<env>/backend.tf):

  backend "azurerm" {
    resource_group_name   = "$RESOURCE_GROUP"
    storage_account_name  = "$STORAGE_ACCOUNT"
    container_name        = "$CONTAINER_NAME"
    key                   = "aks-${ENVIRONMENT}.tfstate"
  }

Store these environment variables for Terraform:
  export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
  export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
  export ARM_CLIENT_ID="$SP_APP_ID"
  export ARM_CLIENT_SECRET="$(az keyvault secret show --vault-name "$KEYVAULT_NAME" --name "terraform-sp-client-secret" --query value -o tsv)"
  export ARM_USE_OIDC=true

Next steps:
  1. Update terraform/environments/dev/backend.tf with your storage details
  2. Set environment variables above (or use Azure CLI auth)
  3. cd terraform/environments/dev && terraform init && terraform plan

EOF
