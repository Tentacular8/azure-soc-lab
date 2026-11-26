# Phase 2: Endpoints and identity - build record

No secrets in this file: no passwords, no workspace or agent keys. The service
account password in particular stays out of the repo and out of screenshots.
Evidence files follow `docs/evidence-conventions.md`.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| DC01 | `terraform apply` with both flags, 2026-11-25 | Windows Server 2022, `Standard_D2as_v7`, **10.30.20.10 static**, no public IP. Created in 1m4s | phase2-04 |
| SRV01 | `terraform apply` with both flags, 2026-11-25 | Windows Server 2022, `Standard_D2as_v7`, 10.30.20.11 dynamic, no public IP. Created in 1m3s | phase2-04 |
| UBU01 | `terraform apply` with both flags, 2026-11-25 | Ubuntu 24.04, `Standard_D2als_v7`, 10.30.20.4 dynamic, SSH key auth, no public IP. Created in 21s | phase2-04 |
| NAT gateway + public IP | same apply | egress for agent enrollment, attached to all four subnets. The lab's only public IP, outbound only | phase2-04 |
| Auto-shutdown schedules | same apply | DC01, SRV01, UBU01 at 2300 Eastern. They deallocate, which is what stops compute billing | phase2-04 |
| Domain | in-guest on DC01, 2026-11-25 | `soclab.local`, NetBIOS `SOCLAB`, functional level Windows2016Domain. NTDS and DNS services running | phase2-05 |
| VNet DNS cutover | `terraform apply -var="enable_domain_dns=true"` | VNet dns_servers -> 10.30.20.10, in-place update. SRV01 and UBU01 rebooted to pick it up | phase2-05 |
| Domain users | in-guest on DC01, 2026-11-25, in OU `SOCLab` | `jdoe`, `asmith` - ordinary enabled users, no SPN, normal-strength passwords. Phase 3 attacks run AS one of these, so they are deliberately unprivileged | phase2-08 |
| Weak service account `svc_sql` | in-guest, `New-ADUser` with `-ServicePrincipalNames` | DELIBERATE planted target. SPN `MSSQLSvc/srv01.soclab.local:1433` registered (no SQL actually installed - the SPN is what makes it roastable). Password is weak ON PURPOSE for Kerberoasting in Phase 3. The value is NOT in this repo | phase2-08 |
| SRV01 domain join | in-guest, `Add-Computer`, 2026-11-25 | joined `soclab.local`. `PartOfDomain: True`, `Test-ComputerSecureChannel: True` - the machine trust is healthy, not just the name set | phase2-06 |
| Sysmon | pushed to DC01 and SRV01 via `az vm run-command`, 2026-11-25 | Sysmon64 with the SwiftOnSecurity filtered config (`sysmonconfig-export.xml`), installed to `C:\Tools\Sysmon`. Service Running on both; events generating (process-create id 1, file-create id 11). Lands in `WindowsEvent`, NOT covered by the free 500 MB benefit | phase2-09 |
| Azure Monitor Agent | portal / Terraform | installed on all three VMs | |
| DCR - security events | portal | `Microsoft-SecurityEvent` stream; this is what triggers the 500 MB/node/day benefit | |
| DCR - Sysmon | portal | custom log path, filtered; lands in `WindowsEvent`, billed per GB | |
| MDE onboarding | Defender for Servers Plan 2 | all three devices Onboarded | |
| Entra ID diagnostic settings | portal | sign-in and audit logs to the workspace | |
| Azure Activity connector | Sentinel | subscription-level activity into the workspace | |

Two things a reviewer should not misread:

The weak service account is **intentional**. It exists so the Kerberoasting
attack in Phase 3 has something to attack. It is recorded here as a design
decision, not an oversight.

The 500 MB/node/day Defender benefit only applies to data arriving through the
`Microsoft-SecurityEvent` stream in a custom DCR. Creating a DCR alone does not
trigger it, and Sysmon never qualifies - it lands in `WindowsEvent` and is billed
per GB. That is why the Sysmon config is filtered hard.

## What went wrong
| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |
| Agents installed (extension "Succeeded") but no data landed - every table including Heartbeat was empty | Azure Monitor Agent authenticates with the VM's system-assigned managed identity, and the VMs were built without one. The extension dropped its binary (dir 1.47.1.0 present) but the AzureMonitorAgent service never installed, and the agent could not authenticate | added `identity { type = "SystemAssigned" }` to all three VMs (in-place update, no rebuild), then restarted them so the extension re-ran and installed the service with the identity present | phase2-11 |
| The SecurityEvent DCR failed to apply: `400 InvalidPayload / InvalidOutputTable` | the SecurityEvent table did not exist in the workspace. It is gated behind the Security/SecurityInsights solution, which needs the `Microsoft.OperationsManagement` provider - a subscription-scope registration the RG-scoped identity cannot do | reverted SecurityEvent to the portal connector, which provisions the table, solution and DCR together. Diagnosed with `az rest` against the DCR and tables APIs to get the exact reason, not the vague Terraform error | phase2-10 |
| `New-ADUser` / `Set-ADAccountPassword` created accounts that stayed `Enabled=False` three times (jdoe, then svc_sql twice) | the password did not meet the domain policy (min 7 chars, 3 of 4 classes, complexity on), so the password set silently failed while the account object was still created. A created-but-passwordless account cannot be enabled | set a policy-valid password with `Set-ADAccountPassword -Reset` then `Enable-ADAccount`. For the weak account the trick is a password weak to a wordlist but still legal to the policy - a capitalised dictionary word plus a digit | phase2-08 |
| Bastion rejected `SOCLAB\labadmin` on SRV01 repeatedly, looking like a wrong password | not a password problem. Event 4625 substatus `0xC0000064` is NO SUCH USER, not `0xC000006A` (bad password), and `TargetUserName` showed the whole string `SOCLAB\labadmin` arriving as the user name - the backslash never became a domain separator. The DC confirmed it: `badPwdCount` 0, so no bad-password attempt ever reached the domain | used the UPN form `labadmin@soclab.local` instead. Worked first time, same password | phase2-07 |
| SRV01 still showed DNS 168.63.129.16 and could not resolve the domain right after the DNS flip | the query beat the reboot. `az vm restart --no-wait` returns immediately, and Azure VMs only pick up a changed VNet DNS setting on their next DHCP lease renewal | waited for the restart to finish and re-checked: 10.30.20.10, uptime 1 minute. Not a fault - the documented behaviour, and the reason the runbook says to reboot the members | phase2-05 |
| A post-apply check reported that all three VMs had public IPs | the query, not the infrastructure. `az vm list -d --query "[?publicIps!=null]"` matches everything, because az returns an empty STRING rather than null when a VM has no public IP | re-verified against the objects that would actually hold one - the resource group's public-ip list (one, the NAT gateway's) and each NIC's `ipConfigurations[0].publicIPAddress` (all None) | phase2-04 |

## Actual cost
Expected: a few dollars of compute across the build. Standing cost after this
phase is storage for the three VMs (~$24/mo if kept) plus Sysmon ingestion.
Deallocate between sessions - shutting down from inside the guest OS does not
stop billing.

| Date | What | Cost |
| --- | --- | --- |
