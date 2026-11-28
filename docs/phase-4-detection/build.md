# Phase 4: Detection engineering - build record

Built 2026-11-28, straight after the Phase 3 attack runs, against the
`Sentinel-Logging` workspace. Two Phase 3 hunts promoted to standing Sentinel
analytics rules, deployed as Terraform.

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| `detections/sigma/*.yml` | hand-written Sigma | source of truth: kerberoasting_4769, local_admin_added_4732 | the two files |
| `detections/kql/*.kql` | sigma-cli (local-admin) / hand-finalized (kerberoast) | converted + schema-adapted KQL | the two files |
| `detections/pipelines/securityevent_table.yml` | hand-written | seeds `query_table = SecurityEvent` before azure_monitor | the file |
| Sentinel analytics rules | `terraform apply` | `azurerm_sentinel_alert_rule_scheduled` x2, hourly, entity mappings | terraform/analytics.tf |
| CI workflow | GitHub Actions | PyYAML structural gate + non-blocking convert | .github/workflows/detections.yml |
| Pinned toolchain | venv / requirements.txt | sigma-cli 1.0.6, pySigma 0.11.23, kusto backend 0.4.5 | detections/requirements.txt |

Both rules verified Enabled in the workspace, and each rule's exact query was
run against the live data: the Kerberoast rule returned exactly one hit
(`svc_sql`, excluding krbtgt and DC01$), and the local-admin rule returned the
`backdooradm -> Administrators` add. Attack -> telemetry -> deployed detection,
proven end to end.

## What went wrong
| Symptom | Cause | Fix | 
| --- | --- | --- |
| `sigma convert` / `sigma check`: "'str' object is not callable" | Negation bug in the pinned pySigma 0.11.x: any condition containing `not` fails to parse. The newer pySigma 2.x line has no such bug, but the Kusto backend has not been updated for 2.0 (it crashes on import), so 0.11 is the only self-consistent set. | CI gate is a PyYAML structural validator (`detections/validate_sigma.py`), not `sigma check`. The Kerberoast exclusions are applied in hand-finalized KQL. |
| `sigma convert`: "Unable to determine table name" | Our logsource uses `service: security` with no category; the Kusto backend maps by category/EventID, neither of which it had. | `detections/pipelines/securityevent_table.yml` (priority 1, runs before azure_monitor) seeds `query_table = SecurityEvent`. |
| Kerberoast KQL returned nothing in this workspace | 4769 fields (ServiceName, TargetUserName, TicketOptions, TicketEncryptionType, IpAddress) are NOT materialized `SecurityEvent` columns here - only in the raw `EventData` XML. The generic conversion references them as columns. | Hand-finalized KQL uses `extract(...)` from `EventData`. Documented in phase-3 test.md Finding 1. |
| An RC4-only Kerberoast rule would miss the real roast | The lab roast returned AES256, not RC4 (0x17). | Rule keys on behaviour - a user-account SPN ticket with roast options `0x40810000` - not on encryption type. Phase-3 Finding 2. |

## Actual cost
| Date | What | Cost |
| --- | --- | --- |
| 2026-11-28 | Analytics rules (do not bill); queries ran against ingested data | $0 |
