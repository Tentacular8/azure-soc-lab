# Phase 1: Network as code

## Plan (write before building)
- Objective: build the private lab network from Terraform and reach it through
  the free Bastion Developer service.
- Resources to create: one VNet (10.30.0.0/16) with subnets soc, victims,
  attack, ot; per-subnet NSGs with the segmentation rules and the
  explicit intra-VNet deny that enforces them; a Bastion Developer host (no
  AzureBastionSubnet: the Developer SKU does not use one); and, for the
  segmentation test only, two throwaway `Standard_D2als_v7` VMs in soc and
  attack.
- Design decision and why: no public IPs on lab VMs; one VNet because Bastion
  Developer has no VNet peering; segmentation enforced in code.
- Expected cost and lab hours: near $0. Bastion Developer is free and the
  Phase 2 victim VMs stay gated off. The two test VMs were meant to be B1s,
  which the free account covers - but that size is unavailable to this
  subscription, so they are `Standard_D2als_v7` at $0.0804/hr: about 16 cents
  for an hour's testing. The NAT gateway stays off this phase.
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
