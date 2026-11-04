# Phase 2 victims: a Windows domain controller and member server, and an Ubuntu
# server. All private, no public IP, reached through Bastion.
# Image references verified: Canonical:ubuntu-24_04-lts:server:latest is the
# current Ubuntu 24.04 LTS Gen2 URN.
#
# PHASE GATE: these are Phase 2 resources, and they are off by default. Phase 1
# builds only the network, which is what docs/phase-1-network/plan.md promises
# ("~$0, no VMs yet"). Without this gate a Phase 1 apply would silently build
# three billable VMs. Same pattern as enable_nat_gateway in nat.tf.
#
#   Phase 1:  terraform apply
#   Phase 2:  terraform apply -var="enable_victim_vms=true"
#
# Two B2ms plus one B2s run about $0.21/hour, so deallocate between sessions
# (`az vm deallocate`) rather than leaving them up.

locals {
  victim_count = var.enable_victim_vms ? 1 : 0
}

# --- DC01: Windows Server (domain controller) ---
resource "azurerm_network_interface" "dc01" {
  count               = local.victim_count
  name                = "dc01-nic"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "dc01" {
  count                 = local.victim_count
  name                  = "DC01"
  resource_group_name   = data.azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2ms"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.dc01[0].id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-azure-edition"
    version   = "latest"
  }
}

# --- SRV01: Windows Server (domain member, the main victim) ---
resource "azurerm_network_interface" "srv01" {
  count               = local.victim_count
  name                = "srv01-nic"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "srv01" {
  count                 = local.victim_count
  name                  = "SRV01"
  resource_group_name   = data.azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2ms"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.srv01[0].id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-azure-edition"
    version   = "latest"
  }
}

# --- UBU01: Ubuntu server (Linux victim) ---
resource "azurerm_network_interface" "ubu01" {
  count               = local.victim_count
  name                = "ubu01-nic"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "ubu01" {
  count                 = local.victim_count
  name                  = "UBU01"
  resource_group_name   = data.azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2s"
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.ubu01[0].id]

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

# Promoting DC01 to a domain and joining SRV01 are guest-OS steps, not
# Terraform. See docs/runbooks/phase-2-endpoints.md step 2.
