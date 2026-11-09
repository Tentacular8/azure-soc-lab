# Phase 1: Network as code - build record

Everything in this phase came from `terraform/`. No resource was created by hand
in the portal; that is the point of the phase. Evidence files follow
`docs/evidence-conventions.md`.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| VNet `soc-lab-vnet` | `terraform apply` | 10.30.0.0/16, eastus2 | |
| Subnet `soc` | `terraform apply` | 10.30.10.0/24, `default_outbound_access_enabled = false` | |
| Subnet `victims` | `terraform apply` | 10.30.20.0/24, default outbound disabled | |
| Subnet `attack` | `terraform apply` | 10.30.30.0/24, default outbound disabled | |
| Subnet `ot` | `terraform apply` | 10.30.40.0/24, default outbound disabled | |
| Four per-subnet NSGs | `terraform apply` | one per role subnet, associated to that subnet | |
| Allow rule 100 | `terraform apply` | 22/3389 inbound from `var.bastion_source_prefix`, all four NSGs | |
| Allow rules 200-220 | `terraform apply` | attack->victims, victims->victims, victims->attack | |
| Deny rule 4000 | `terraform apply` | deny inbound from the `VirtualNetwork` tag on all four NSGs | |
| Bastion Developer host | `terraform apply` | free SKU, no AzureBastionSubnet, no public IP | |
| NAT gateway (optional) | `terraform apply -var="enable_nat_gateway=true"` | off by default; bills hourly, so only on for sessions that need egress | |
| test-soc, test-attack | `terraform apply -var="enable_segmentation_test=true"` | `Standard_D2als_v7`, throwaway, built only to prove the NSG rules then destroyed | |

The deny rule at 4000 is the one that matters. Azure's built-in
`AllowVnetInBound` at 65000 permits all intra-VNet traffic, and this lab is a
single VNet, so without an explicit deny the segmentation in the three allow
rules would not actually be enforced. Capture a screenshot of the effective
rules showing 4000 evaluated after 100-220.

## What went wrong
| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |
| First apply built 24 of 25; Bastion failed with `400 BastionHostVirtualNetworkNotFound ... not found in region eastus2 or is not in a Succeeded state` | the VNet existed but was mid-`Updating` from the subnet-NSG associations. `azurerm_bastion_host` references only the VNet, so Terraform ran them in parallel | re-applied (succeeded in 11s, same config) and added `depends_on` on the NSG associations so Bastion goes last on a fresh build | phase1-03-apply-and-drift-check.txt |
| Test VMs failed with `409 SkuNotAvailable: Standard_B1s is currently not available in location eastus2` | the classic B-series is not offered to this subscription at all - absent from the catalogue in eastus2, eastus and centralus, with the v2 series reporting NotAvailableForSubscription. A subscription restriction, not regional capacity | moved to `Standard_D2als_v7`; ruled out a region change by checking two other regions rather than assuming | |

Expect at least one entry here. The source address for Bastion Developer is not
documented by Microsoft; `var.bastion_source_prefix` defaults to 168.63.129.16
with `AzureLoadBalancer` and then `VirtualNetwork` as fallbacks. Whatever the
first connection needs, record it.

## Actual cost
Expected ~$0 (Bastion Developer is free, no VMs in this phase). The NAT gateway
bills hourly whenever it is on.

| Date | What | Cost |
| --- | --- | --- |
