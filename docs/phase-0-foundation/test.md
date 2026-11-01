# Phase 0: Tenant and trials - test record

Written after the build. Every row is a claim with a file behind it in
`evidence/`.

## Tests
| Test | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- |
| All four trial end dates fall within one week | yes | | | |
| `az account show` returns the subscription | subscription active, IDs redacted in the capture | | | |
| `terraform version` | installed and on PATH | v1.16.6; on the user PATH, needs a new shell | phase0-01-tooling-versions.txt | yes |
| `az version` | installed and on PATH | 2.91.0; needs a new shell to resolve | phase0-01-tooling-versions.txt | yes |
| Budget alert exists on `soc-lab` | $80/month, two alert rules | | | |
| Daily cap set on the workspace | 1 GB/day | | | |
| Terraform identity can create in `soc-lab` | succeeds | | | |
| Terraform identity cannot touch resources outside `soc-lab` | denied | | | |
| MFA required at admin sign-in | prompt appears | | | |

The last two are negative tests: the expected result is a refusal. A scoped
identity that is correctly blocked outside its resource group is a passing test,
and better evidence than any success screenshot.

## Checkpoint
From `docs/runbooks/phase-0-1-setup.md`:

- [ ] All four trials started the same week
- [ ] Budget alert and Log Analytics daily cap set
- [ ] Tooling versions and the repo URL recorded
- [ ] MFA on the admin account, recovery codes stored offline
- [ ] Terraform identity scoped to `soc-lab` with Contributor, not Global Admin
