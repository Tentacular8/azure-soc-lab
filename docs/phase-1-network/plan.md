# Phase 1: Network as code

## Plan (write before building)
- Objective: build the private lab network from Terraform and reach it through
  the free Bastion Developer service.
- Resources to create: one VNet (10.30.0.0/16) with subnets soc, victims,
  attack, ot; per-subnet NSGs with the segmentation rules and the
  explicit intra-VNet deny that enforces them; a Bastion Developer host (no
  AzureBastionSubnet: the Developer SKU does not use one).
- Design decision and why: no public IPs on lab VMs; one VNet because Bastion
  Developer has no VNet peering; segmentation enforced in code.
- Expected cost and lab hours: ~$0 (Bastion Developer is free; no VMs yet).
- Teardown method: `terraform destroy`, or leave it (no VMs running).

## Records
- `build.md` - what was actually built, what broke, what it cost (filled while building)
- `test.md` - the tests, their evidence and the phase checkpoint (filled after)
- `evidence/` - screenshots and output files, named per `docs/evidence-conventions.md`

## Close out
- Learned:
- Open items:
- Torn down:
