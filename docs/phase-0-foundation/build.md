# Phase 0: Tenant and trials - build record

Filled in as the tenant was built. No secrets: no passwords, recovery codes,
tenant IDs or subscription IDs. Evidence files follow
`docs/evidence-conventions.md`.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| Azure free account | portal, azure.microsoft.com | $200 credit, 30 days from <date> | |
| Microsoft 365 E5 trial | portal | 25 licences, one month; Entra ID P2 + Defender suite; licence assigned to self | |
| Sentinel workspace | Defender portal | eastus2; first 10 GB/day free for 31 days | |
| Defender for Cloud trial | portal | 30-day trial, Defender for Servers Plan 2 on the subscription | |
| Pay-as-you-go upgrade | portal | done inside the 30 days; remaining credit still runs its full term | |
| MFA on the admin account | Entra ID | recovery codes stored offline, not in this repo | |
| Resource group `soc-lab` | portal | eastus2; everything lab-related lives here | |
| Terraform identity | Entra ID | Contributor, scoped to the `soc-lab` resource group only | |
| Budget alert | Cost Management | scope `soc-lab`, monthly, $80, alerts at 50% actual and 100% forecast | |
| Log Analytics daily cap | Sentinel workspace | 1 GB/day | |
| Laptop tooling | winget | Terraform 1.16.6, Azure CLI 2.91.0; Git already present | phase0-01-tooling-versions.txt |
| SSH key pair | `ssh-keygen -t ed25519` | ED25519, fingerprint SHA256:9CAC1WWzJgv49yTLDLGLJvNTGZbnMgDAk0dk8ZkID9M; private key in ~/.ssh, never in the repo | phase0-01-tooling-versions.txt |

Step 4 (laptop tooling) was done BEFORE Steps 1-3 on purpose. Installing
Terraform and the Azure CLI costs nothing and starts no trial clocks, so the
four 30-day windows are not burning while software downloads. The runbook lists
tooling as Step 4, but it has no dependency on the tenant existing.

## What went wrong
Record every failure and how it was diagnosed, including the small ones. This is
the most valuable section in the document.

| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |

## Actual cost
Expected ~$0 for this phase (covered by the $200 credit and the trials).

| Date | What | Cost |
| --- | --- | --- |
