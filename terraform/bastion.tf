# Azure Bastion. Two SKUs are selectable through var.bastion_sku:
#
#   Developer (default): free, shared infrastructure. It needs NO
#   AzureBastionSubnet and no public IP, so it takes virtual_network_id instead
#   of an ip_configuration block. One VM connection at a time, $0 when idle.
#   This is what Phases 0-2 used.
#
#   Basic (or Standard): a dedicated, provisioned host with its own
#   AzureBastionSubnet and a public IP. It bills ~$0.19/hour for as long as it
#   exists - a Bastion cannot be deallocated, only deleted - so it is opt-in,
#   not the idle default, and is destroyed at teardown.
#
# WHY BASIC EXISTS: on 2026-11-28 the Developer SKU's shared broker failed
# service-side - every VM returned "error in requesting a session / HTTP request
# timed out", Resource Health read "Unknown", and recreating the Developer host
# did not help. The config was proven healthy (VMs running, agent Ready, NSG
# rule 100 allowing the Bastion source ahead of the 4000 deny). Microsoft's
# documented workaround for this failure mode is to move off the shared
# Developer tier to a dedicated SKU. See docs/deviations.md item 20.
#
# ORDERING: a Bastion refuses a VNet that is not in a "Succeeded" state
# (400 BastionHostVirtualNetworkNotFound ... "is not in a Succeeded state").
# Subnet and NSG-association changes put the VNet into "Updating", so this host
# depends_on the NSG associations to force it to deploy last, after the VNet
# settles. This also matters on a SKU switch, which replaces the host.

locals {
  # Any SKU other than Developer is a dedicated host that needs its own subnet
  # and public IP.
  bastion_dedicated = var.bastion_sku != "Developer"
}

# Dedicated SKUs require a subnet named exactly "AzureBastionSubnet", minimum
# /26. It is deliberately NOT part of local.subnets, which keeps two things off
# it: the NAT gateway (Microsoft does not support a NAT gateway on
# AzureBastionSubnet) and an NSG (optional for Bastion - omitting it avoids the
# dedicated-SKU inbound-rule requirements a Bastion NSG would impose).
resource "azurerm_subnet" "bastion" {
  count                = local.bastion_dedicated ? 1 : 0
  name                 = "AzureBastionSubnet"
  resource_group_name  = data.azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.lab.name
  address_prefixes     = [var.bastion_subnet_cidr]
}

# Public IP for a dedicated Bastion. Standard SKU + Static allocation is
# required. It belongs to the Bastion host, not to any VM, so the "no lab VM has
# a public IP" rule still holds - same as the NAT gateway's public IP.
resource "azurerm_public_ip" "bastion" {
  count               = local.bastion_dedicated ? 1 : 0
  name                = "soc-lab-bastion-pip"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_bastion_host" "lab" {
  name                = "soc-lab-bastion"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  sku                 = var.bastion_sku

  # Developer binds to the VNet directly; a dedicated SKU binds through an
  # ip_configuration into AzureBastionSubnet with a public IP. Exactly one of
  # these applies, decided by local.bastion_dedicated.
  virtual_network_id = local.bastion_dedicated ? null : azurerm_virtual_network.lab.id

  dynamic "ip_configuration" {
    for_each = local.bastion_dedicated ? [1] : []
    content {
      name                 = "bastion-ipcfg"
      subnet_id            = azurerm_subnet.bastion[0].id
      public_ip_address_id = azurerm_public_ip.bastion[0].id
    }
  }

  depends_on = [azurerm_subnet_network_security_group_association.lab]
}
