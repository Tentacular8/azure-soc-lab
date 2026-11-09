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
| test-soc, test-attack | `terraform apply -var="enable_segmentation_test=true"` | `Standard_D2als_v7`, throwaway, built only to prove the NSG rules then destroyed | phase1-04, phase1-05, phase1-06 |

The deny rule at 4000 is the one that matters. Azure's built-in
`AllowVnetInBound` at 65000 permits all intra-VNet traffic, and this lab is a
single VNet, so without an explicit deny the segmentation in the three allow
rules would not actually be enforced. Proven on 2026-11-09: both directions
between `attack` and `soc` hung for the full timeout and returned exit 124.
See test.md. Still worth capturing one day: the portal's effective-rules view
showing 4000 evaluated after 100-220, which is the same fact drawn rather than
observed.

## What went wrong
| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |
| First apply built 24 of 25; Bastion failed with `400 BastionHostVirtualNetworkNotFound ... not found in region eastus2 or is not in a Succeeded state` | the VNet existed but was mid-`Updating` from the subnet-NSG associations. `azurerm_bastion_host` references only the VNet, so Terraform ran them in parallel | re-applied (succeeded in 11s, same config) and added `depends_on` on the NSG associations so Bastion goes last on a fresh build | phase1-03-apply-and-drift-check.txt |
| Test VMs failed with `409 SkuNotAvailable: Standard_B1s is currently not available in location eastus2` | the classic B-series is not offered to this subscription at all - absent from the catalogue in eastus2, eastus and centralus, with the v2 series reporting NotAvailableForSubscription. A subscription restriction, not regional capacity | moved to `Standard_D2als_v7`; ruled out a region change by checking two other regions rather than assuming | |

The source address for Bastion Developer is not documented by Microsoft;
`var.bastion_source_prefix` defaults to 168.63.129.16 with `AzureLoadBalancer`
and then `VirtualNetwork` as fallbacks. **Settled 2026-11-09:** the default is
right. Both test VMs logged the Bastion session as
`Last login ... from 168.63.129.16`, so allow rule 100 is matching a real
address and neither fallback was needed. See test.md.

## Teardown of the test pair
Destroyed 2026-11-09 at 13:00 local (18:00:51Z, per the Azure activity log).
`terraform apply` with no flag — `enable_segmentation_test` defaults to false,
so dropping the flag is what plans the destroy. The plan was read before it ran
and was exactly four objects: the two VMs and their two NICs. Nothing else in
the phase was touched.

`terraform destroy` is the wrong command here and the runbook now says so.
It does not read the flags; it targets everything in state, which is the whole
Phase 1 network with Bastion in it. The resource-group data source protects the
Sentinel workspace from that mistake but not the network.

Verified empty afterwards, because a deleted VM can leave an orphaned OS disk
behind and an orphaned disk keeps billing:

| Check | Result |
| --- | --- |
| `az vm list -g SOC-Lab` | empty |
| `az disk list -g SOC-Lab` | empty |
| `az network nic list -g SOC-Lab` | empty |
| `az resource list -g SOC-Lab` | 7 objects: VNet, 4 NSGs, Bastion, Sentinel-Logging |
| VNet provisioning state | `Succeeded`, all four subnets still NSG-associated |

One hygiene fix came out of this. `terraform plan -out=<file>` writes every
variable VALUE into the plan file in cleartext, `win_admin_password` included,
and `.gitignore` was not catching `*.tfplan`. It is now, and the history was
checked: no plan file or tfvars has ever been committed.

## Actual cost
Expected ~$0 (Bastion Developer is free, no VMs in this phase). The NAT gateway
bills hourly whenever it is on.

| Date | What | Cost |
| --- | --- | --- |
| 2026-11-09 | test-soc + test-attack, 2 x `Standard_D2als_v7` Linux, up ~1h45m (11:15-13:00 local) | ~$0.28 compute, computed from $0.0804/VM-hour. Not yet confirmed against the billing portal, which lags 8-24 hours |
