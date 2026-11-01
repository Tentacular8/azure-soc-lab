# SOC Lab on Azure

A home Security Operations Center lab built on Microsoft Azure, as a portfolio
project. It covers the SOC workflow end to end: endpoints and identity feeding
Microsoft Sentinel, attacks run with Atomic Red Team, detections written as code
(Sigma to KQL and SPL), automated response with Logic Apps, and a second SIEM
(Splunk) and second cloud (AWS).

Built and documented phase by phase. Each phase has a plan, a build record, a
test record and evidence under `docs/`.

## Stack
- SIEM: Microsoft Sentinel (Defender portal, KQL)
- EDR: Microsoft Defender for Endpoint (Defender for Servers Plan 2)
- Identity: Entra ID, Defender for Identity
- Second SIEM: Splunk Free (BOTS v3 dataset)
- Automation: Logic Apps, Sentinel automation rules; Jira for tickets
- Detection as code: Sigma, pySigma, GitHub Actions, Sentinel Repositories
- Infrastructure as code: Terraform (azurerm), AWS in Phase 7
- Network and OT: VNet flow logs, CISA Malcolm, GRFICS

## Phases
| Phase | Focus |
| --- | --- |
| 0 | Tenant and trials |
| 1 | Network as code |
| 2 | Endpoints and identity |
| 3 | Attack and detect |
| 4 | Detection engineering |
| 5 | Automate and respond |
| 6 | Network and OT |
| 7 | Second cloud, second SIEM |

## Getting started
See `CLAUDE.md` for the full brief and guardrails. In short: do Phase 0 in the
portal (start the trials, set a budget alert and a Log Analytics daily cap),
then from `terraform/` run `terraform init`, `terraform plan`, review it, and
`terraform apply`.

> This repo drives a real Azure tenant. Review every `terraform plan` before
> applying. Never commit secrets. Deallocate VMs between sessions.
