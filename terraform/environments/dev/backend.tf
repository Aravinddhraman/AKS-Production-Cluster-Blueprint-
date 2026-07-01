terraform {
  backend "azurerm" {
    resource_group_name   = "ocl-dev-rg"  # Will be created by bootstrap
    storage_account_name  = "ocldevstate"  # Will be created by bootstrap
    container_name        = "tfstate"
    key                   = "aks-dev.tfstate"
  }
}
