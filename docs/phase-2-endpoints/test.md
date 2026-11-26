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

## Telemetry verified (2026-11-25)
| Feed | Table | Status | Evidence |
| --- | --- | --- | --- |
| Agents reporting | Heartbeat | all 3 VMs (DC01, SRV01, UBU01) | phase2-11 |
| Windows Security events (code DCR) | SecurityEvent | flowing: DC01 433, SRV01 98. Event IDs 4624/4672/4688 confirmed collected; 4769 will appear when Phase 3 requests a service ticket | phase2-04..11 |
| Sysmon (code DCR) | Event | flowing: DC01 85, SRV01 68 | phase2-09 |
| Linux syslog (code DCR) | Syslog | agent reporting; auth.warning test event sent, filter is Warning+ so a quiet box is sparse | phase2-11 |
| Entra sign-in / audit | SigninLogs | diagnostic setting created; no rows yet - Entra diagnostics can lag and need an actual sign-in. Confirm on the Phase 3 day | |
| Azure Activity | AzureActivity | connector to confirm; no rows yet | |

The endpoint half - SecurityEvent and Sysmon, the telemetry Phase 3 detects on -
is confirmed end to end. The identity and control-plane feeds (SigninLogs,
AzureActivity) are set up but had no data in the window; both are expected to
populate with time and a trigger, and are re-checked before Phase 3 uses them.

The road here was long and is documented in build.md's what-went-wrong table:
Sentinel was never onboarded (deviation 19), the SecurityEvent table needed a
solution the scoped identity could not provision, and the VMs lacked the managed
identity AMA needs. Each was a real finding, caught before Phase 4 rather than
during it.

## Checkpoint
From `docs/runbooks/phase-2-endpoints.md`:

- [ ] Three VMs from Terraform, all private, reachable through Bastion
- [ ] A working domain with SRV01 joined
- [ ] Sysmon and AMA collecting, Sysmon config filtered
- [ ] All three devices Onboarded in Defender for Endpoint
- [ ] Entra sign-in/audit logs and Azure Activity flowing into Sentinel
- [ ] A Sysmon process event and an Entra sign-in both returned by hunting
