# Phase 1 segmentation test: two throwaway VMs that prove the NSG rules work.
#
# WHY THIS EXISTS: the Phase 1 checkpoint requires "you can reach a test VM
# through Bastion, and a blocked subnet-to-subnet path is refused". Neither is
# testable without VMs, and the three victims in vms.tf all sit in one subnet,
# so they cannot demonstrate a blocked path between subnets. These two can.
#
# WHAT THEY PROVE, together:
#   POSITIVE - Bastion reaches both of them. That is rule 100 working, and it is
#              also the first live proof of var.bastion_source_prefix, which
#              Microsoft does not document for the Developer SKU.
#   NEGATIVE - from test-attack you cannot reach test-soc. soc and attack have no
#              allow rule between them, so deny-vnet-inbound at 4000 refuses it.
#              Without that rule the built-in AllowVnetInBound at 65000 would
#              permit it and the connection would succeed - which is exactly the
#              hole the deny rule closes. A timeout here is a PASS.
#
# HOW TO RUN IT:
#   terraform apply -var="enable_segmentation_test=true"
#   terraform output segmentation_test_ips          # note both private IPs
#   Bastion into test-attack, then:   nc -vz <test-soc ip> 22    -> must time out
#   Bastion into test-soc, then:      nc -vz <test-attack ip> 22 -> must time out
#   Screenshot both, then tear them down:
#   terraform apply                                  # flag defaults back to false
#
# SIZE: Standard_D2als_v7, the cheapest size this subscription can actually
# create. B1s was the original choice because the free account covers 750 hours
# a month of it, but the classic B-series is not offered to this subscription in
# any region checked, so that benefit is unreachable. There is no 1-vCPU option
# in what remains. At $0.0804/hr the pair costs about 16 cents for an hour's
# testing. They are deliberately temporary - do not build the lab on them.

locals {
  test_subnets = var.enable_segmentation_test ? toset(["soc", "attack"]) : toset([])
}

resource "azurerm_network_interface" "test" {
  for_each            = local.test_subnets
  name                = "test-${each.key}-nic"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab[each.key].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "test" {
  for_each              = local.test_subnets
  name                  = "test-${each.key}"
  resource_group_name   = data.azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_D2als_v7"
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.test[each.key].id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

output "segmentation_test_ips" {
  description = "Private IPs of the Phase 1 test VMs. Empty unless enable_segmentation_test is true."
  value       = { for k, v in azurerm_network_interface.test : k => v.private_ip_address }
}
