terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  # Authenticates from your `az login` session by default.

  # Do not let Terraform register Azure resource providers.
  #
  # By default azurerm registers a long list of resource providers at
  # SUBSCRIPTION scope on every plan. The Terraform identity is deliberately
  # Contributor on the soc-lab resource group only (Phase 0 Step 2.3), so it has
  # no */register/action at subscription scope and every plan fails with 403
  # AuthorizationFailed - on providers this lab does not even use (DataProtection,
  # Cdn, DevTestLab...).
  #
  # Registration is a subscription-level operation and belongs to the admin
  # account, not to the scoped identity. Register what the lab needs once, as
  # admin, and leave this at "none":
  #
  #   az provider register --namespace Microsoft.Network    # Phase 1
  #   az provider register --namespace Microsoft.Compute    # Phase 2
  #   az provider register --namespace Microsoft.Insights   # Phase 2 (DCRs)
  #
  # TRADE-OFF: any future resource type in a namespace nobody has registered will
  # fail at apply with a "provider not registered" error instead of Terraform
  # quietly fixing it. That is the correct behaviour for a least-privilege
  # identity - the failure tells you a subscription-level change is needed.
  resource_provider_registrations = "none"
}
