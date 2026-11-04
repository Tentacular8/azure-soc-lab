# Azure Bastion Developer: free, one VM connection at a time, no VNet peering
# (which is why the whole lab lives in one VNet).
#
# The Developer SKU is shared infrastructure: unlike Basic/Standard/Premium it
# needs NO AzureBastionSubnet and no public IP, so none is created here. It
# takes virtual_network_id instead of an ip_configuration block. Verified
# against the azurerm provider docs and the Microsoft SKU comparison, which
# lists East US 2 as a supported Developer region.
#
# ORDERING: this resource references only the VNet, so Terraform's implicit
# dependency graph lets it run in parallel with the subnets and the subnet-NSG
# associations. Those modify the VNet, which puts it in an "Updating" state, and
# Bastion refuses a VNet that is not "Succeeded":
#
#   400 BastionHostVirtualNetworkNotFound: The virtual network ... was not found
#   in region eastus2 or is not in a Succeeded state
#
# The VNet was there the whole time; it was simply mid-update. Depending on the
# NSG associations forces Bastion to go last, and because the associations
# depend on the subnets, that covers the whole chain. Implicit dependencies only
# cover what a resource references - when something is affected by changes it
# does not reference, the dependency has to be explicit.
resource "azurerm_bastion_host" "lab" {
  name                = "soc-lab-bastion"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  sku                 = "Developer"
  virtual_network_id  = azurerm_virtual_network.lab.id

  depends_on = [azurerm_subnet_network_security_group_association.lab]
}
