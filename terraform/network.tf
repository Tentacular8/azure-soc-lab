locals {
  subnets = {
    soc     = "10.30.10.0/24" # Splunk, Velociraptor, tools, AI runner
    victims = "10.30.20.0/24" # Windows DC + member, Ubuntu
    attack  = "10.30.30.0/24" # Kali, Atomic test runner
    ot      = "10.30.40.0/24" # Malcolm sensor + GRFICS (Phase 6)
  }
}

# The resource group is created BY HAND in Phase 0 Step 2.2, not by Terraform.
# Referencing it instead of declaring it does two things: apply works against a
# tenant where it already exists, and `terraform destroy` cannot delete it - so
# the Sentinel workspace living in that group survives a teardown of the lab.
#
# Deliberate divergence from the Blueprint, whose sample code declares this as a
# resource while its own Step 2 has you create it by hand. See docs/deviations.md.
data "azurerm_resource_group" "lab" {
  name = var.rg_name
}

resource "azurerm_virtual_network" "lab" {
  name                = "soc-lab-vnet"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  address_space       = [var.vnet_cidr]
}

resource "azurerm_subnet" "lab" {
  for_each             = local.subnets
  name                 = each.key
  resource_group_name  = data.azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.lab.name
  address_prefixes     = [each.value]

  # Explicitly private. Azure retired default outbound access for API versions
  # after 2026-03-31, but the azurerm provider still defaults this argument to
  # true, so leaving it out would hand every lab VM Azure's implicit outbound
  # address - the opposite of the Blueprint's "no public IPs, egress through
  # NAT". Outbound comes from the NAT gateway in nat.tf instead.
  default_outbound_access_enabled = false
}
