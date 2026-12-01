terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 5.15" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.10" }
    random  = { source = "hashicorp/random", version = "~> 3.7" }
  }
  backend "azurerm" {} # settings passed to `terraform init` (step 2.1)
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}
provider "azuread" {}
