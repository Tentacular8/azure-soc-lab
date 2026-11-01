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
    and record which one works.
  DESC
  type        = string
  default     = "168.63.129.16"
}
