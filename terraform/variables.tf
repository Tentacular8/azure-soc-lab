variable "location" {
  description = "Azure region. East US 2 supports Bastion Developer and the VNet TAP preview."
  type        = string
  default     = "eastus2"
}

variable "rg_name" {
  description = "Resource group that scopes the whole lab (and the budget)."
  type        = string
  default     = "soc-lab"
}

variable "vnet_cidr" {
  description = "Address space for the lab VNet."
  type        = string
  default     = "10.30.0.0/16"
}

variable "admin_username" {
  description = "Local admin username for the lab VMs."
  type        = string
  default     = "labadmin"
}

variable "win_admin_password" {
  description = "Windows local admin password. Put this in terraform.tfvars (never committed) or a Key Vault."
  type        = string
  sensitive   = true
}

variable "ssh_public_key" {
  description = "SSH public key for the Linux VM."
  type        = string
}

variable "enable_nat_gateway" {
  description = <<-DESC
    Attach a NAT gateway so the private subnets have outbound internet access.
    Required for agent enrollment (AMA, Defender for Endpoint) in Phase 2, so
    turn it on for a lab session. It bills hourly even when idle, so it defaults
    to off: `terraform apply -var="enable_nat_gateway=true"`.
  DESC
  type        = bool
  default     = false
}

variable "bastion_source_prefix" {
  description = <<-DESC
    Source for the inbound 22/3389 rule that lets Bastion Developer reach the
    lab VMs. Defaults to the Azure platform address 168.63.129.16 (what the
    AzureLoadBalancer service tag resolves to). Microsoft documents the
    target-subnet NSG rule only for the dedicated Bastion SKUs, so if the first
    Bastion connection fails, try "AzureLoadBalancer" and then "VirtualNetwork"
    and record which one works. Used only for the Developer SKU; a dedicated
    Bastion (bastion_sku = Basic/Standard) sources from bastion_subnet_cidr.
  DESC
  type        = string
  default     = "168.63.129.16"
}

variable "bastion_sku" {
  description = <<-DESC
    Azure Bastion SKU. "Developer" (default) is free, shared, needs no subnet or
    public IP, and costs $0 when idle - it is what Phases 0-2 used. "Basic" is a
    dedicated, provisioned host with its own AzureBastionSubnet and public IP; it
    bills ~$0.19/hour for as long as it EXISTS (a Bastion cannot be deallocated,
    only deleted), so it is not the idle default. Switch to it for a working
    session when the Developer shared broker is failing:
      terraform apply -var="bastion_sku=Basic" ...
    Then destroy it at teardown. See docs/deviations.md item 20.
  DESC
  type        = string
  default     = "Developer"
  validation {
    condition     = contains(["Developer", "Basic", "Standard"], var.bastion_sku)
    error_message = "bastion_sku must be one of: Developer, Basic, Standard."
  }
}

variable "bastion_subnet_cidr" {
  description = <<-DESC
    CIDR for the AzureBastionSubnet, used only when bastion_sku is a dedicated
    SKU (Basic/Standard). Must be at least /26, sit inside the VNet, and not
    overlap the role subnets (10.30.{10,20,30,40}.0/24). Ignored for Developer.
  DESC
  type        = string
  default     = "10.30.250.0/26"
}

variable "enable_victim_vms" {
  description = <<-DESC
    Build the Phase 2 victim VMs (DC01, SRV01, UBU01). Off by default so a
    Phase 1 apply builds only the network, which is what the Phase 1 plan
    promises. Turn it on for Phase 2:
      terraform apply -var="enable_victim_vms=true"
    About $0.45/hour for all three while running - two Windows D2as_v7 at
    $0.1830 and one Linux D2als_v7 at $0.0804 - which is roughly $10.70 a day
    left on. Deallocate between sessions; `enable_auto_shutdown` is the net.
  DESC
  type        = bool
  default     = false
}

variable "enable_segmentation_test" {
  description = <<-DESC
    Build the two throwaway Phase 1 test VMs (test-soc, test-attack) that prove
    the NSG rules. Off by default; turn on for the test, then off again:
      terraform apply -var="enable_segmentation_test=true"
    Standard_D2als_v7, about $0.16/hour for the pair. The Blueprint's B1s would
    have been covered by the free account, but the B-series is not available to
    this subscription at all - see docs/deviations.md item 11.
  DESC
  type        = bool
  default     = false
}

variable "dc01_private_ip" {
  description = <<-DESC
    Static private address for DC01, which is also the lab's DNS server once it
    is promoted. Must sit inside the victims subnet (10.30.20.0/24) and outside
    the five addresses Azure reserves in every subnet (.0-.3 and .255).
    Changing this after DC01 exists forces the VM to be recreated.
  DESC
  type        = string
  default     = "10.30.20.10"
}

variable "enable_domain_dns" {
  description = <<-DESC
    Point the VNet's DNS at DC01 so the lab can resolve soclab.local. Leave off
    while building: until DC01 is promoted it is not a DNS server, and a VM
    pointed at a DNS server that does not answer cannot reach Windows Update or
    enroll its agents. Turn on AFTER promoting DC01, then reboot the members so
    they pick the setting up on their next DHCP lease.
  DESC
  type        = bool
  default     = false
}

variable "enable_auto_shutdown" {
  description = <<-DESC
    Azure auto-shutdown schedules on the victim VMs. DEFAULTS TO ON, unlike
    every other flag here, and the asymmetry is deliberate: the other flags
    default to off because turning them on costs money, and this one defaults
    to on because turning it off costs money. A VM forgotten over a weekend is
    about $32, and the budget alert lags 8-24 hours so it cannot catch it.

    Auto-shutdown deallocates, which is what actually stops compute billing -
    shutting down inside the guest OS does not.

    Needs the Microsoft.DevTestLab resource provider registered (admin, once):
      az provider register --namespace Microsoft.DevTestLab
  DESC
  type        = bool
  default     = true
}

variable "auto_shutdown_time" {
  description = "Auto-shutdown time, 24-hour HHmm in auto_shutdown_timezone."
  type        = string
  default     = "2300"
}

variable "auto_shutdown_timezone" {
  description = "Windows timezone name for the shutdown schedule, e.g. \"Eastern Standard Time\"."
  type        = string
  default     = "Eastern Standard Time"
}

variable "auto_shutdown_notification_email" {
  description = <<-DESC
    Optional address to warn before auto-shutdown. Empty disables the
    notification entirely - the shutdown still happens. Set it if you want the
    chance to postpone while you are still working.
  DESC
  type        = string
  default     = ""
}
