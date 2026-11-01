# Phase 2 victims: a Windows domain controller and member server, and an Ubuntu
# server. All private, no public IP, reached through Bastion.
# Image references verified: Canonical:ubuntu-24_04-lts:server:latest is the
# current Ubuntu 24.04 LTS Gen2 URN.

# --- DC01: Windows Server (domain controller) ---
resource "azurerm_network_interface" "dc01" {
  name                = "dc01-nic"
  resource_group_name = azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "dc01" {
  name                  = "DC01"
  resource_group_name   = azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2ms"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.dc01.id]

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
  name                = "srv01-nic"
  resource_group_name = azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "srv01" {
  name                  = "SRV01"
  resource_group_name   = azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2ms"
  admin_username        = var.admin_username
  admin_password        = var.win_admin_password
  network_interface_ids = [azurerm_network_interface.srv01.id]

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
  name                = "ubu01-nic"
  resource_group_name = azurerm_resource_group.lab.name
  location            = var.location
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.lab["victims"].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "ubu01" {
  name                  = "UBU01"
  resource_group_name   = azurerm_resource_group.lab.name
  location              = var.location
  size                  = "Standard_B2s"
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.ubu01.id]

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
