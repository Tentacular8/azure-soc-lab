# Phase 0: Tenant and trials - build record

Filled in as the tenant was built. No secrets: no passwords, recovery codes,
tenant IDs or subscription IDs. Evidence files follow
`docs/evidence-conventions.md`.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| Azure free account | portal, azure.microsoft.com | $200 credit, 30 days from <date> | |
| Resource group | portal | created as `SOC-Lab`, eastus2. Azure is case-insensitive here, so Terraform's `soc-lab` default resolves to it | |
| Microsoft 365 E5 trial | portal | 25 licences, one month; Entra ID P2 + Defender suite; licence assigned to self | |
| Log Analytics workspace | Azure portal | `Sentinel-Logging`, eastus2, `pergb2018` (pay-as-you-go, not a commitment tier), 30-day retention | |
| Microsoft Sentinel | Azure portal (believed enabled; see correction) | **CORRECTION 2026-11-25**: this never actually onboarded at the ARM level. The Defender portal showed a Sentinel experience, but `Microsoft.SecurityInsights` had no onboarding state, so SecurityInsights-gated features silently did nothing. Properly onboarded in code in Phase 2 (sentinel.tf). See docs/deviations.md item 19 | |
| Defender for Cloud trial | portal | 30-day trial, Defender for Servers Plan 2 on the subscription | |
| Pay-as-you-go upgrade | portal | done inside the 30 days; remaining credit still runs its full term | |
| MFA on the admin account | Entra ID / Security Defaults | recovery codes stored offline, not in this repo | |
| Terraform identity | Entra ID + resource group IAM | `Terraform01`, a Member (not a guest); Contributor scoped to the resource group only | |
| Budget alert | Cost Management | scope `soc-lab`, monthly, $80, alerts at 50% actual and 100% forecast | |
| Log Analytics daily cap | workspace | 1 GB/day | |
| Laptop tooling | winget | Terraform 1.16.6, Azure CLI 2.91.0; Git already present | phase0-01-tooling-versions.txt |
| SSH key pair | `ssh-keygen -t ed25519` | ED25519, fingerprint SHA256:9CAC1WWzJgv49yTLDLGLJvNTGZbnMgDAk0dk8ZkID9M; private key in ~/.ssh, never in the repo | phase0-01-tooling-versions.txt |

Step 4 (laptop tooling) was done BEFORE Steps 1-3 on purpose. Installing
Terraform and the Azure CLI costs nothing and starts no trial clocks, so the
four 30-day windows are not burning while software downloads. The runbook lists
tooling as Step 4, but it has no dependency on the tenant existing.

The resource group was also created earlier than the runbook's Step 2.2, because
the Log Analytics workspace and the budget both need it to exist first. The
runbook has since been corrected to create it in Step 1.

## What went wrong
Every failure and how it was diagnosed, including the small ones. This is the
most valuable section in the document.

| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |
| Defender portal had no "Connect a workspace" option, then Microsoft Sentinel vanished from the left nav | the page had not finished loading; the Sentinel nav entry on a partially loaded page is not a real connection. Separately, the Defender portal cannot CREATE a workspace - it only connects one that already has Sentinel enabled | created the Log Analytics workspace in the Azure portal and enabled Sentinel on it there; the Defender portal connection then existed already via auto-onboarding | |
| `ssh-keygen` failed with "No such file or directory" | `C:\Users\<user>\.ssh` did not exist; ssh-keygen does not create its parent directory, and the message reads as though the key is missing rather than the folder | created the folder, then re-ran ssh-keygen | |
| `az login` rejected the Terraform UPN: "that Microsoft account doesn't exist" | the sign-in window was collapsed, hiding the work/school option, so the personal Microsoft account path was used - a work UPN does not resolve there | expanded the window and chose work sign-in. `az login --tenant <id>` forces the same thing by skipping the common endpoint | |
| `az consumption budget list` returned RBACAccessDenied | the Terraform identity is Contributor on one resource group; Cost Management reads need subscription scope | not a fault - expected for a scoped identity. Budget verification is portal and screenshot only | |

## Actual cost
Expected ~$0 for this phase (covered by the $200 credit and the trials).

| Date | What | Cost |
| --- | --- | --- |
