terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 3.116.0, < 4.0.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0.0"
    }
  }

  backend "azurerm" {
    resource_group_name  = "<TFSTATE_RESOURCE_GROUP>"  # Resource group of the pre-created storage account for Terraform state
    storage_account_name = "<TFSTATE_STORAGE_ACCOUNT>" # Storage account name
    container_name       = "tfstate"                   # Container name
    key                  = "stackgen-aks.tfstate"      # Terraform state file for this environment
  }
}

provider "azurerm" {
  features {}
}
