# Phase 1: Network as code

## Plan (write before building)
- Objective: build the private lab network from Terraform and reach it through
  the free Bastion Developer service.
- Resources to create: one VNet (10.30.0.0/16) with subnets soc, victims,
  attack, ot; per-subnet NSGs with the segmentation rules; AzureBastionSubnet
  and a Bastion Developer host.
- Design decision and why: no public IPs on lab VMs; one VNet because Bastion
  Developer has no VNet peering; segmentation enforced in code.
- Expected cost and lab hours: ~$0 (Bastion Developer is free; no VMs yet).
- Teardown method: `terraform destroy`, or leave it (no VMs running).

## Build record
| Resource | How created | Key config | Screenshot |
| --- | --- | --- | --- |

## Test record
| Test | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- |
| Allowed path (test VMs) | connects | | | |
| Blocked subnet-to-subnet | times out | | | |

## Close out
- Learned:
- Open items:
- Torn down:
