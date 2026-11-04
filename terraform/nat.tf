# Outbound internet for lab sessions.
#
# Every subnet is created private (default_outbound_access_enabled = false), so
# the VMs have NO outbound path until a NAT gateway is attached. The agents need
# one: Azure Monitor Agent enrollment, the Defender for Endpoint extension,
# Windows Update and the Sysmon download all require egress. Phase 2 will build
# but never onboard without it.
#
# COST GATE: a NAT gateway bills hourly whether or not traffic flows (roughly
# $0.045/hr, about $32/month if left up) plus a per-GB data processing charge.
# That is why it is behind a flag rather than always on - it would otherwise
# break the Blueprint's "near $0 when idle".
#
#   lab session:  terraform apply -var="enable_nat_gateway=true"
#   session over: terraform apply        (flag defaults back to false)
#
# The public IP here belongs to the NAT gateway, not to a VM. The rule that no
# lab VM has a public IP still holds.

locals {
  nat_count = var.enable_nat_gateway ? 1 : 0
}

resource "azurerm_public_ip" "nat" {
  count               = local.nat_count
  name                = "soc-lab-nat-pip"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "lab" {
  count                   = local.nat_count
  name                    = "soc-lab-nat"
  resource_group_name     = data.azurerm_resource_group.lab.name
  location                = var.location
  sku_name                = "Standard"
  idle_timeout_in_minutes = 4
}

resource "azurerm_nat_gateway_public_ip_association" "lab" {
  count                = local.nat_count
  nat_gateway_id       = azurerm_nat_gateway.lab[0].id
  public_ip_address_id = azurerm_public_ip.nat[0].id
}

resource "azurerm_subnet_nat_gateway_association" "lab" {
  for_each       = { for k, v in local.subnets : k => v if var.enable_nat_gateway }
  subnet_id      = azurerm_subnet.lab[each.key].id
  nat_gateway_id = azurerm_nat_gateway.lab[0].id
}
