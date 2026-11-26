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
# SIZES: the Blueprint specifies B2ms and B2s. Neither is available to this
# subscription - the classic B-series is absent from the SKU catalogue in
# eastus2, eastus and centralus alike, and the v2 B-series reports
# NotAvailableForSubscription. It is a subscription restriction, not a regional
# one, so these are the nearest equivalents on v7 hardware:
#   D2as_v7   2 vCPU,  8 GB  -> replaces B2ms   $0.1830/hr Windows
#   D2als_v7  2 vCPU,  4 GB  -> replaces B2s    $0.0804/hr Linux
# Specs match exactly; only the price and the burst behaviour change. See
# docs/deviations.md item 11.
#
# All three running is about $0.45/hour - roughly $10.70 a day, which would
# exhaust the $200 credit in under three weeks. Deallocate between sessions
# (`az vm deallocate`); do not rely on the budget alert, which lags 8-24 hours.

locals {
  victim_count = var.enable_victim_vms ? 1 : 0
}

# --- DC01: Windows Server (domain controller) ---
# DC01's address is STATIC, unlike every other NIC in the lab. Once DC01 is a
# domain controller it is also the DNS server for soclab.local, and the VNet's
# dns_servers setting has to name a fixed address. Pointing infrastructure at
# "whatever Azure handed out" is the thing to avoid here.
#
# Not a deallocation concern: a dynamic private address is held by the NIC and
# released only when the NIC is deleted, moved to another subnet, or switched
# to static - stopping the VM does not move it. See docs/deviations.md item 13.
resource "azurerm_network_interface" "dc01" {
  count               = local.victim_count
  name                = "dc01-nic"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Static"
    private_ip_address            = var.dc01_private_ip
  }
}

resource "azurerm_windows_virtual_machine" "dc01" {
  count                 = local.victim_count
  name                  = "DC01"
  resource_group_name   = data.azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_D2as_v7"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.dc01[0].id]

  # Azure Monitor Agent authenticates with the VM's system-assigned
  # managed identity. Without it AMA installs but never reports - no
  # Heartbeat, no data. Added 2026-11-25 after exactly that symptom.
  identity {
    type = "SystemAssigned"
  }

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
  size                  = "Standard_D2as_v7"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.srv01[0].id]

  # Azure Monitor Agent authenticates with the VM's system-assigned
  # managed identity. Without it AMA installs but never reports - no
  # Heartbeat, no data. Added 2026-11-25 after exactly that symptom.
  identity {
    type = "SystemAssigned"
  }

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
  size                  = "Standard_D2als_v7"
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.ubu01[0].id]

  # Azure Monitor Agent authenticates with the VM's system-assigned
  # managed identity. Without it AMA installs but never reports - no
  # Heartbeat, no data. Added 2026-11-25 after exactly that symptom.
  identity {
    type = "SystemAssigned"
  }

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
