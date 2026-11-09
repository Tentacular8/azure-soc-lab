# Phase 2: Endpoints and identity - build record

No secrets in this file: no passwords, no workspace or agent keys. The service
account password in particular stays out of the repo and out of screenshots.
Evidence files follow `docs/evidence-conventions.md`.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| DC01 | `terraform apply -var="enable_victim_vms=true"` | Windows Server 2022, `Standard_D2as_v7`, victims subnet, no public IP | |
| SRV01 | `terraform apply -var="enable_victim_vms=true"` | Windows Server 2022, `Standard_D2as_v7`, victims subnet, no public IP | |
| UBU01 | `terraform apply -var="enable_victim_vms=true"` | Ubuntu 24.04, `Standard_D2als_v7`, victims subnet, SSH key auth, no public IP | |
| Domain | in-guest on DC01 | forest name, functional level | |
| Domain users and groups | in-guest | count, names, group membership | |
| Weak service account | in-guest | DELIBERATE: SPN set, weak password, for Kerberoasting in Phase 3 | |
| SRV01 domain join | in-guest | joined to the domain | |
| Sysmon | in-guest, DC01/SRV01 | config used, filtered; lands in `WindowsEvent` | |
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

## Actual cost
Expected: a few dollars of compute across the build. Standing cost after this
phase is storage for the three VMs (~$24/mo if kept) plus Sysmon ingestion.
Deallocate between sessions - shutting down from inside the guest OS does not
stop billing.

| Date | What | Cost |
| --- | --- | --- |
