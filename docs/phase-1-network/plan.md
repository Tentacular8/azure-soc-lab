# Phase 1: Network as code

## Plan (write before building)
- Objective: build the private lab network from Terraform and reach it through
  the free Bastion Developer service.
- Resources to create: one VNet (10.30.0.0/16) with subnets soc, victims,
  attack, ot; per-subnet NSGs with the segmentation rules and the
  explicit intra-VNet deny that enforces them; a Bastion Developer host (no
  AzureBastionSubnet: the Developer SKU does not use one); and, for the
  segmentation test only, two throwaway B1s VMs in soc and attack.
- Design decision and why: no public IPs on lab VMs; one VNet because Bastion
  Developer has no VNet peering; segmentation enforced in code.
- Expected cost and lab hours: ~$0. Bastion Developer is free, the Phase 2
  victim VMs stay gated off, and the two test VMs are B1s, which the free
  account covers for 12 months. The NAT gateway stays off this phase.
- Teardown method: re-apply with no flags to drop the test VMs; `terraform
  destroy` for the network. The resource group is a data source, not a Terraform
  resource, so destroy cannot take the Sentinel workspace with it.

## Records
- `build.md` - what was actually built, what broke, what it cost (filled while building)
- `test.md` - the tests, their evidence and the phase checkpoint (filled after)
- `evidence/` - screenshots and output files, named per `docs/evidence-conventions.md`

## Close out
- Learned:
- Open items:
- Torn down:
