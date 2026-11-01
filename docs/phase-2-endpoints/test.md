# Phase 2: Endpoints and identity - test record

Written after the build. Every row is a claim with a file behind it in
`evidence/`. Save query evidence as the query text plus its result rows in one
frame.

## Tests
| Test / technique | ATT&CK ID | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- | --- |
| Sysmon process event in advanced hunting | - | rows returned | | | |
| Entra sign-in in `SigninLogs` | - | rows returned | | | |
| Azure Activity rows in the workspace | - | rows returned | | | |
| `SecurityEvent` rows from DC01 and SRV01 | - | rows returned | | | |
| All three devices Onboarded in MDE | - | three devices, Onboarded | | | |
| SRV01 is domain joined | - | joined, resolves the domain | | | |
| All three VMs reachable through Bastion | - | connects, one at a time | | | |
| No VM has a public IP | - | none listed | | | |
| Sysmon volume over 24h | - | within the daily cap, well under 1 GB | | | |

The last row is a cost control, not a feature test. Sysmon is the ingestion dial
for the whole project; measure it here before Phase 3 adds attack volume.

## Checkpoint
From `docs/runbooks/phase-2-endpoints.md`:

- [ ] Three VMs from Terraform, all private, reachable through Bastion
- [ ] A working domain with SRV01 joined
- [ ] Sysmon and AMA collecting, Sysmon config filtered
- [ ] All three devices Onboarded in Defender for Endpoint
- [ ] Entra sign-in/audit logs and Azure Activity flowing into Sentinel
- [ ] A Sysmon process event and an Entra sign-in both returned by hunting
