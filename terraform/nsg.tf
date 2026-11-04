# One network security group per role subnet. Rules follow the Blueprint's
# segmentation table.
#
# WHY A DENY RULE EXISTS: Azure's default rules are not deny-by-default inside a
# virtual network. Every NSG carries AllowVnetInBound at priority 65000, which
# permits all traffic between subnets of the same VNet. The whole lab is one
# VNet (Bastion Developer has no peering), so without an override the attacker
# subnet can reach the SOC subnet and the Blueprint's segmentation is a diagram,
# not a control. `deny_vnet_inbound` at priority 4000 is what makes it real.
# Rules are evaluated low number first and stop at the first match, so the allow
# rules at 100-299 still take effect.
#
# BASTION DEVELOPER SOURCE: the Developer SKU is shared infrastructure with no
# AzureBastionSubnet in our VNet, so there is no Bastion subnet range to scope
# to. We allow 22/3389 from the Azure platform address 168.63.129.16, which is
# also what the AzureLoadBalancer service tag resolves to. Microsoft documents
# the target-subnet rule only for the dedicated SKUs, so this is the one rule
# the first live Bastion connection has to prove. If it fails, widen
# var.bastion_source_prefix (try "AzureLoadBalancer", then "VirtualNetwork"
# temporarily) and record what actually worked in the phase-1 build record.

locals {
  # Every role subnet gets an NSG. `ot` is included so the Phase 6 subnet is not
  # a hole in the segmentation while it sits empty.
  nsg_subnets = ["soc", "victims", "attack", "ot"]

  # The allowed lateral paths from the Blueprint's segmentation table. Each rule
  # is inbound on the destination subnet's NSG, sourced from a subnet CIDR.
  lateral_rules = {
    "allow-attack-to-victims" = {
      nsg      = "victims"
      source   = "attack"
      priority = 200
      note     = "attacks"
    }
    "allow-victims-to-victims" = {
      nsg      = "victims"
      source   = "victims"
      priority = 210
      note     = "Active Directory"
    }
    "allow-victims-to-attack" = {
      nsg      = "attack"
      source   = "victims"
      priority = 220
      note     = "reverse shells, C2 callbacks"
    }
  }
}

resource "azurerm_network_security_group" "lab" {
  for_each            = toset(local.nsg_subnets)
  name                = "nsg-${each.key}"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
}

# 100 - admin access through Bastion Developer (RDP + SSH) to every role subnet.
resource "azurerm_network_security_rule" "bastion_in" {
  for_each                    = toset(local.nsg_subnets)
  name                        = "allow-bastion-rdp-ssh"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_ranges     = ["22", "3389"]
  source_address_prefix       = var.bastion_source_prefix
  destination_address_prefix  = "*"
  resource_group_name         = data.azurerm_resource_group.lab.name
  network_security_group_name = azurerm_network_security_group.lab[each.key].name
}

# 200-299 - the lateral paths the lab deliberately allows.
resource "azurerm_network_security_rule" "lateral" {
  for_each                    = local.lateral_rules
  name                        = each.key
  priority                    = each.value.priority
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = local.subnets[each.value.source]
  destination_address_prefix  = "*"
  resource_group_name         = data.azurerm_resource_group.lab.name
  network_security_group_name = azurerm_network_security_group.lab[each.value.nsg].name
}

# 4000 - everything else inside the VNet is denied. This overrides the built-in
# AllowVnetInBound (65000) and is what blocks attack -> soc. Platform traffic
# (168.63.129.16, AzureLoadBalancer health probes) is not part of the
# VirtualNetwork tag, so it is unaffected; outbound is left alone so agents can
# reach Azure through the NAT gateway.
resource "azurerm_network_security_rule" "deny_vnet_inbound" {
  for_each                    = toset(local.nsg_subnets)
  name                        = "deny-vnet-inbound"
  priority                    = 4000
  direction                   = "Inbound"
  access                      = "Deny"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = "VirtualNetwork"
  destination_address_prefix  = "*"
  resource_group_name         = data.azurerm_resource_group.lab.name
  network_security_group_name = azurerm_network_security_group.lab[each.key].name
}

resource "azurerm_subnet_network_security_group_association" "lab" {
  for_each                  = toset(local.nsg_subnets)
  subnet_id                 = azurerm_subnet.lab[each.key].id
  network_security_group_id = azurerm_network_security_group.lab[each.key].id
}

# NOT added, deliberately:
# - soc -> soc. The old TODO in this file asked for it, but the Blueprint's
#   segmentation table has no such row and its subnet table puts a single tools
#   VM in soc (Splunk, Velociraptor and the AI runner on one host), so there is
#   no intra-subnet traffic to allow. The artifact wins. If soc ever gets a
#   second VM, add it here at priority 230.
# - Phase 6: ot <-> soc for the Malcolm sensor and GRFICS. The ot subnet stays
#   isolated except for Bastion until that phase needs it.
# - Phase 6/7: victims -> soc if Velociraptor agents or a Splunk forwarder have
#   to call home. That contradicts the Blueprint's "nothing in the lab can
#   reach the soc subnet", so decide it deliberately and write the reasoning
#   into the phase plan rather than opening it here.
