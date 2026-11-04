# Phase 1: Network as code - test record

Written after the build. Every row is a claim with a file behind it in
`evidence/`.

## Tests
| Test | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- |
| `terraform validate` | configuration is valid | Success, exit 0 | phase1-01-terraform-init-validate.txt | yes |
| `terraform fmt -check -recursive` | no files need formatting | all files already formatted | phase1-01-terraform-init-validate.txt | yes |
| `terraform plan` after apply | no changes | | | |
| Bastion reaches test-attack and test-soc | connects | | | |
| Blocked subnet-to-subnet (attack -> soc) | times out | | | |
| Blocked subnet-to-subnet (soc -> attack) | times out | | | |
| No lab VM has a public IP | none listed | | | |
| Subnets show default outbound access disabled | disabled | | | |
| Effective NSG rules on `soc` | deny 4000 present, evaluated after the allows | | | |
| NAT gateway absent by default | not created | | | |

`terraform plan` reporting no changes right after an apply is the real proof the
infrastructure matches the code. Save the plan output as a text file, not a
screenshot.

The blocked `attack -> soc` test is the most valuable row here: it proves the
segmentation is enforced rather than assumed. A timeout is a pass.

Both directions matter. `soc -> attack` has no allow rule either, so if only one
direction is refused the rules are not doing what the diagram claims. Run the
test with the two throwaway VMs from `terraform/segmentation-test.tf`, following
Step 8 of the Phase 0-1 runbook, then destroy them.

## Checkpoint
From `docs/runbooks/phase-0-1-setup.md`:

- [ ] `terraform plan` reports no changes after apply
- [ ] You can reach a test VM through Bastion; a blocked path is refused
- [ ] Network diagram committed
- [ ] Terraform and README pushed; nothing from `.gitignore` committed
