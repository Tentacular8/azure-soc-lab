# Azure Bastion Developer: free, one VM connection at a time, no VNet peering
# (which is why the whole lab lives in one VNet).
#
# The Developer SKU is shared infrastructure: unlike Basic/Standard/Premium it
# needs NO AzureBastionSubnet and no public IP, so none is created here. It
# takes virtual_network_id instead of an ip_configuration block. Verified
# against the azurerm provider docs and the Microsoft SKU comparison, which
# lists East US 2 as a supported Developer region.
resource "azurerm_bastion_host" "lab" {
  name                = "soc-lab-bastion"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  sku                 = "Developer"
  virtual_network_id  = azurerm_virtual_network.lab.id
}
