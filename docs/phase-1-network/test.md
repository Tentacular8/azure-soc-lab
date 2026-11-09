# Phase 1: Network as code - test record

Written after the build. Every row is a claim with a file behind it in
`evidence/`.

## Tests
| Test | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- |
| `terraform validate` | configuration is valid | Success, exit 0 | phase1-01-terraform-init-validate.txt | yes |
| `terraform fmt -check -recursive` | no files need formatting | all files already formatted | phase1-01-terraform-init-validate.txt | yes |
| `terraform plan` after apply | no changes | no changes to the network. The only diffs ever planned after the build were the two intentional test VMs and, later, their removal | phase1-03-apply-and-drift-check.txt, phase1-06-test-vm-teardown.txt | yes |
| Bastion reaches test-attack and test-soc | connects | both connected in the browser, no client and no public IP. `Last login ... from 168.63.129.16` in both banners | phase1-04, phase1-05 | yes |
| Blocked subnet-to-subnet (attack -> soc) | times out | hung the full 5s, `exit: 124` (timeout's kill code), 2026-11-09 17:54 UTC | phase1-04-attack-to-soc-blocked.png | yes |
| Blocked subnet-to-subnet (soc -> attack) | times out | hung the full 5s, `exit: 124`, 2026-11-09 17:56 UTC | phase1-05-soc-to-attack-blocked.png | yes |
| No lab VM has a public IP | none listed | no `publicIPAddresses` object in the group at all, so there is nothing to misconfigure | phase1-06-test-vm-teardown.txt | yes |
| Subnets show default outbound access disabled | disabled | the VMs could not reach changelogs.ubuntu.com: `Failed to connect ... Check your Internet connection`. `default_outbound_access_enabled = false` and no NAT gateway means no egress | phase1-04, phase1-05 | yes |
| NSG rule order on `soc` | deny 4000 present, above the built-in allow at 65000 | confirmed on all four NSGs: 100 allow-bastion, 200-220 the lateral allows where they apply, 4000 deny-vnet-inbound, then Azure's 65000 AllowVnetInBound. The portal shows the same list and confirms the NSG is attached to 1 subnet | phase1-07-nsg-rule-order.txt, phase1-08-nsg-soc-rule-order-portal.png | yes |
| NAT gateway absent by default | not created | group contains 7 objects and none is a NAT gateway | phase1-06-test-vm-teardown.txt | yes |

`terraform plan` reporting no changes right after an apply is the real proof the
infrastructure matches the code. Save the plan output as a text file, not a
screenshot.

The blocked `attack -> soc` test is the most valuable row here: it proves the
segmentation is enforced rather than assumed. A timeout is a pass.

Both directions matter. `soc -> attack` has no allow rule either, so if only one
direction is refused the rules are not doing what the diagram claims. Run the
test with the two throwaway VMs from `terraform/segmentation-test.tf`, following
Step 8 of the Phase 0-1 runbook, then destroy them.

## What the result actually says
The probe was:

    timeout 5 bash -c "cat < /dev/null > /dev/tcp/<target>/22"; echo "exit: $?"

Both directions returned `exit: 124` after hanging the full five seconds. 124 is
`timeout`'s own code for "I killed it", so the TCP handshake never finished and
no response of any kind came back.

That is the shape of a drop, and the shape matters more than the failure. An
NSG deny silently discards the packet, so the client waits. A host that was
reachable with nothing listening on 22 would have sent a RST and bash would have
printed `Connection refused` instantly. Fast failure would have meant the path
was open and the test was wrong; the hang is the control working.

Three things were proven at once, two of them unplanned:

1. `deny-vnet-inbound` at 4000 beats Azure's built-in `AllowVnetInBound` at
   65000. In a single-VNet lab this is the only reason the subnets are separate
   at all - without it every subnet reaches every other subnet by default.
2. `var.bastion_source_prefix` is correct. Microsoft publishes no source address
   for Bastion Developer, so 168.63.129.16 was the Blueprint's best guess and an
   open question in the runbook. `Last login ... from 168.63.129.16` in both
   banners closes it with an observation instead of a citation.
3. The subnets really have no egress. Both VMs failed to reach
   changelogs.ubuntu.com, which is `default_outbound_access_enabled = false`
   doing its job with no NAT gateway attached. Worth remembering in Phase 2:
   anything that must download an agent needs
   `terraform apply -var="enable_nat_gateway=true"` first.

## Checkpoint
From `docs/runbooks/phase-0-1-setup.md`:

- [x] `terraform plan` reports no changes after apply
- [x] You can reach a test VM through Bastion; a blocked path is refused
- [x] Network diagram committed (docs/network-diagram.md)
- [x] Terraform and README pushed; nothing from `.gitignore` committed - history
      checked, no tfstate, tfvars or plan file has ever been committed

The rule order is captured as text in phase1-07-nsg-rule-order.txt: all four
NSGs show deny-vnet-inbound at 4000 sitting above Azure's AllowVnetInBound at
65000, which is the whole mechanism in one listing.

phase1-08 is the portal's own rendering of the same thing, captured live on
nsg-soc. Three details it adds that the CLI listing does not:

- **Custom security rules: 2 inbound, 0 outbound.** Only rules 100 and 4000 are
  ours on this NSG. Everything else in the list is Azure's.
- **Associated with: 1 subnets, 0 network interfaces.** The NSG is attached at
  the subnet, which is why it governed the test VMs without anything being
  configured on their NICs - and why it still governs the subnet now that no
  VM exists.
- The outbound side, which the segmentation test never touched:
  `AllowInternetOutBound` at 65001 is still open. The test VMs could not reach
  the internet because the SUBNET has no egress path
  (`default_outbound_access_enabled = false`, no NAT gateway), not because an
  NSG blocked them. Two different mechanisms, same symptom. Worth keeping
  straight in Phase 2, when a VM that cannot download an agent could be either.

A correction to what this file said earlier. Azure's **Effective security
rules** view is computed per network interface — `az network nic
list-effective-nsg` takes a NIC, and the portal reaches that view through a
VM's Networking blade. With no VMs in the lab there is no NIC, so that specific
view cannot be opened at all right now; it would need the test pair back.

What can be read with no VMs is the NSG's own rules list with Azure's default
rules shown, which carries the same fact. That is what phase1-07 is. The
difference is worth knowing: the NSG blade shows what is CONFIGURED, while the
effective view shows what Azure COMPUTED for one NIC after combining every NSG
in its path. They agree here because each subnet has exactly one NSG and no
NIC-level NSG exists. Worth opening the effective view once in Phase 2, when
there are real VMs to point it at.
