# Phase 0: Tenant and trials - test record

Written after the build. Every row is a claim with a file behind it in
`evidence/`. Rows marked "az" were read back from Azure rather than taken from
the portal screen that created them — verification, not assumption.

## Tests
| Test | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- |
| All four trial end dates fall within one week | yes | | | |
| `terraform version` | installed and on PATH | v1.16.6 | phase0-01-tooling-versions.txt | yes |
| `az version` | installed and on PATH | 2.91.0 | phase0-01-tooling-versions.txt | yes |
| `az account show` returns the subscription | active, signed in as the Terraform identity | Azure subscription 1, Enabled, Terraform01 | phase0-02-tenant-verification.txt | yes |
| Resource group exists in eastus2 | `soc-lab`, eastus2 | `SOC-Lab`, eastus2 (az) | phase0-02-tenant-verification.txt | yes |
| Workspace on a pay-as-you-go tier | not a commitment tier | `pergb2018` (az) | phase0-02-tenant-verification.txt | yes |
| Daily cap set on the workspace | 1 GB/day | DailyCapGB 1.0 (az) | phase0-02-tenant-verification.txt | yes |
| Role assignment scoped to the resource group | scope ends in /resourceGroups/soc-lab | confirmed, not subscription scope (az) | phase0-02-tenant-verification.txt | yes |
| Terraform identity cannot touch resources outside `soc-lab` | denied / not listed | `az group list` returns only SOC-Lab (az) | phase0-02-tenant-verification.txt | yes |
| Budget alert exists on `soc-lab` | $80/month, two alert rules | portal only - the scoped identity cannot read Cost Management | | |
| MFA required at sign-in | prompt appears | prompted when registering the Terraform account | | |
| Terraform identity can create in `soc-lab` | succeeds | not yet proven - first `terraform apply` is the test | | |

Two of these are negative tests: the expected result is a refusal. A scoped
identity that is correctly blocked outside its resource group is a passing test,
and better evidence than any success screenshot. The same is true of
`az consumption budget list` being denied — recorded in `build.md` rather than
here, because it proves the scoping rather than the budget.

The last row stays open on purpose. Nothing has been applied against the tenant,
so the identity's write permission is still untested. Phase 1's apply is the
proof.

## Checkpoint
From `docs/runbooks/phase-0-1-setup.md`:

- [ ] All four trials started the same week
- [x] Budget alert and Log Analytics daily cap set
- [x] Tooling versions and the repo URL recorded
- [ ] MFA on the admin account, recovery codes stored offline
- [x] Terraform identity scoped to `soc-lab` with Contributor, not Global Admin
- [ ] Resource providers registered by the admin account (Step 5b)
