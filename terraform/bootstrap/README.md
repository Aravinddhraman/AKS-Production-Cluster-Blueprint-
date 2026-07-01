# Bootstrap Terraform Remote State

Run this module **once per subscription** to create the Azure Storage account and service principal used for Terraform remote state locking.

## Prerequisites

```bash
# Authenticate to Azure
az login
az account set --subscription "<subscription-id>"
```

## Usage

```bash
cd terraform/bootstrap
terraform init
terraform plan -var="location=eastus"
terraform apply
```

## Outputs

| Output | Description |
|--------|-------------|
| `storage_account_name` | Storage account for TF state |
| `container_name` | Blob container for state files |
| `tf_state_resource_group` | RG containing the storage account |
| `sp_client_id` | Service principal for CI/CD (GitHub Actions) |
| `sp_tenant_id` | Azure tenant ID |

## Bootstrap Output (Example)

```json
{
  "storage_account_name":         "stterraformstate",
  "container_name":               "tfstate",
  "tf_state_resource_group":      "rg-terraform-state",
  "sp_client_id":                 "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
  "sp_tenant_id":                 "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
}
```

Store `sp_client_id` and `sp_tenant_id` as GitHub Actions secrets:
- `AZURE_CLIENT_ID` = `sp_client_id`
- `AZURE_TENANT_ID` = `sp_tenant_id`
- `AZURE_SUBSCRIPTION_ID` = your subscription ID

The service principal secret (`sp_client_secret`) should be stored in Azure Key Vault (not in GitHub Secrets):
```bash
az keyvault secret set \
  --vault-name kv-terraform-state \
  --name sp-client-secret \
  --value "$(terraform output -raw sp_client_secret)"
```

## What This Creates

| Resource | Name Pattern | Purpose |
|----------|-------------|---------|
| Resource Group | `rg-terraform-state-<location>` | Container for state infrastructure |
| Storage Account | `stfstate<random>` | GRS-enabled, versioning, soft delete |
| Blob Container | `tfstate` | State lock file storage |
| Service Principal | `sp-terraform-<location>` | Terraform apply identity for GitHub Actions |
| Role Assignment | `Storage Blob Data Contributor` | SP gets write access to state container |

## Evidence

- `Azure/terraform/bootstrap/` — Module directory created
- `Azure/scripts/bootstrap-storage.sh` — Script for equivalent Azure CLI setup (planned)
