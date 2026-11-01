# SOC Lab Blueprint — the map

Condensed from the living Blueprint artifact:
https://claude.ai/artifact/VDJSCt9dHfnU5BTE9fYxG6
If this file and the artifact disagree, the artifact wins. Do not substitute
tools or approaches that are not listed here.

## Why Azure
The SOC analyst's own tools live in Azure: the SIEM (Sentinel), the EDR (Defender
for Endpoint) and the identity system (Entra ID) share one tenant, and the SC-200
certification maps to it. AWS is the bigger cloud and joins in Phase 7 as a log
source, so you still learn CloudTrail and GuardDuty. Region is East US 2 because
it has the free Bastion Developer service and the virtual network TAP preview.

## Tool decisions (use these, not alternatives)
| Function | Tool |
| --- | --- |
| SIEM | Microsoft Sentinel (Defender portal, KQL) |
| Second SIEM | Splunk Free + BOTS v3 dataset |
| EDR | Defender for Endpoint (Defender for Servers Plan 2) |
| Endpoint logs | Sysmon + Azure Monitor Agent (filtered DCR) |
| Identity | Entra ID; Defender for Identity on DC01 |
| Network telemetry | VNet flow logs; Malcolm sensor via VNet TAP (Phase 6) |
| SOAR | Sentinel automation rules + Logic Apps |
| Case management | Defender incidents + Jira Service Management (free) |
| Threat intel | Defender Threat Intelligence |
| Forensics | Defender live response + Velociraptor |
| Detection testing | Atomic Red Team |
| Detections as code | Sigma -> KQL (pySigma Kusto) and SPL, in GitHub Actions; Sentinel Repositories |
| AI triage | Logic App -> Azure OpenAI (GPT-4.1 mini) |
| Admin access | Azure Bastion Developer |
| Infrastructure as code | Terraform (azurerm); AWS provider in Phase 7 |
| OT | GRFICS + Malcolm |

## Build plan (8 phases)
0. Tenant and trials
1. Network as code
2. Endpoints and identity
3. Attack and detect (Atomic Red Team; AD attacks; triage in Defender)
4. Detection engineering (Sigma -> KQL/SPL in CI; Sentinel Repositories)
5. Automate and respond (Logic Apps playbook; Jira ticket; AI triage comment)
6. Network and OT (VNet flow logs; Malcolm via VNet TAP; GRFICS)
7. Second cloud, second SIEM (AWS CloudTrail/GuardDuty into Sentinel; Splunk + BOTS v3)
Wrap-up: README, ATT&CK coverage map, demo video, make the repo public.

## Cost model
Typical about $58 a month at 40 lab hours; near $0 when idle. Run it as a project:
a concentrated first pass through Phases 0-6 fits inside the overlapping trials
($200 Azure credit, 31-day Sentinel 10 GB/day, 30-day Defender for Servers, 30-day
M365 E5) and can land near $0. Guardrails: budget alert + Log Analytics daily cap,
deallocate VMs between sessions, filter Sysmon (it bills per GB).

## Hardware vs cloud
Stay in the cloud for this (version 2). The SaaS that costs money here — Sentinel,
Defender, Entra — cannot be self-hosted, so buying hardware does not remove the
fees. Hardware only makes sense for a separate always-on open-source lab
(version 1: Wazuh, Security Onion), not as a way to avoid the cloud bill.
