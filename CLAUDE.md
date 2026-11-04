# SOC Lab on Azure — project context for Claude Code

This repo builds a Security Operations Center (SOC) lab on Microsoft Azure as a
portfolio project. The living plan is a Claude artifact (Blueprint v2):
https://claude.ai/artifact/VDJSCt9dHfnU5BTE9fYxG6
This file is the working brief Claude Code reads every session.

## Goal
Learn SOC work end to end and show it as a portfolio piece: detection engineering,
automation, and fluency in the Microsoft security stack (Sentinel, Defender XDR,
Entra ID), plus a second SIEM (Splunk) and a second cloud (AWS).

## Follow the plan, do not improvise
The step runbooks in `docs/runbooks/` are the process. Follow them step by step,
in order. Do NOT swap in different tools, regions, or approaches, and do not go
looking for alternative methods: the decisions are already made in
`docs/blueprint.md`. If a step is unclear, a command fails, or reality differs
from the runbook, STOP and ask me rather than inventing a different path. If this
file or a runbook disagrees with the Blueprint artifact, the artifact wins; say so.

## Design decisions (do not silently change)
- Cloud: Azure, region East US 2 (eastus2).
- SIEM: Microsoft Sentinel, worked in the Defender portal, queried in KQL.
- EDR: Microsoft Defender for Endpoint via Defender for Servers Plan 2.
- Identity: Entra ID (P2 and Defender for Identity come from the M365 E5 trial).
- Second SIEM: Splunk Free with the BOTS v3 dataset.
- Second cloud: AWS (CloudTrail and GuardDuty into Sentinel), added in Phase 7.
- Everything is infrastructure as code (Terraform, azurerm provider).
- One VNet, private subnets, NO public IPs on lab VMs. Admin access is Azure
  Bastion Developer (free). The whole lab is one VNet (Bastion Developer has no
  VNet peering).
- SOAR: Sentinel automation rules and Logic Apps playbooks. Case handoff:
  Defender incidents to Jira Service Management (free plan). AI triage: a Logic
  App step to Azure OpenAI.

## Guardrails — this repo drives a REAL Azure tenant and REAL money
- `terraform apply` creates billable resources. ALWAYS run `terraform plan` and
  let me read it before you apply. Never apply without my go-ahead.
- Keep the Azure budget alert and the Log Analytics daily cap in place (Phase 0).
- Deallocate VMs between sessions: `az vm deallocate`. Shutting down from inside
  the guest OS does NOT stop billing.
- Sentinel ingestion bills per GB. Keep the Sysmon collection filtered; the free
  500 MB/day Defender benefit covers the SecurityEvent table only.
- NEVER commit secrets: no passwords, keys, tfstate, or tfvars. See .gitignore.
- Treat the lab as a project, not a standing service: destroy a phase's resources
  once its evidence is captured, and rebuild from Terraform when needed.

## How we work each phase (controlled change)
Before building anything in the tenant, write `docs/phase-N/plan.md` from
`docs/_templates/phase-template.md`. Fill `build.md` as you create resources
(one row per resource, with evidence), and `test.md` after. Nothing official
is built until the plan exists. The documentation is the deliverable.
Screenshots and output files go in that phase's `evidence/` and follow the
naming and redaction rules in `docs/evidence-conventions.md`.

## Phases
- 0  Tenant and trials           -> docs/phase-0-foundation  (runbook: phase-0-1-setup.md)
- 1  Network as code             -> docs/phase-1-network     (runbook: phase-0-1-setup.md)
- 2  Endpoints and identity      -> docs/phase-2-endpoints   (runbook: phase-2-endpoints.md)
- 3  Attack and detect
- 4  Detection engineering (Sigma -> KQL and SPL in CI)
- 5  Automate and respond (Logic Apps, Jira, AI triage)
- 6  Network and OT (flow logs, Malcolm, GRFICS)
- 7  Second cloud, second SIEM (AWS into Sentinel, Splunk)
- Wrap-up: README, ATT&CK coverage map, demo, make the repo public

## Repo layout
- docs/blueprint.md   the design, tool decisions and build plan (the map)
- docs/runbooks/      step-by-step process per phase (FOLLOW THESE EXACTLY)
- docs/evidence-conventions.md  screenshot naming and redaction rules
- docs/deviations.md  where this repo diverges from the Blueprint, and why
- docs/network-diagram.md  the VNet, subnets, NSG rules and the deny reasoning
- docs/phase-*/       per-phase plan.md, build.md, test.md, evidence/
- terraform/          infrastructure as code (review every plan before apply)
- detections/         Sigma rules and their KQL/SPL output

## Current status
Phase 0 is done: tenant, four trials, MFA, the `soc-lab` resource group, a
scoped Terraform account, an $80 budget alert and a 1 GB/day Log Analytics cap.
Terraform 1.16.6 and Azure CLI 2.91.0 are installed, `az login` works as the
scoped account, and `terraform init` + `validate` pass against azurerm 4.81.0.
Nothing has been applied against the tenant yet.

The terraform/ folder covers Phases 1-2, with each phase gated so an apply
builds only what that phase's plan promises:

    terraform apply                                       # Phase 1: network only
    terraform apply -var="enable_segmentation_test=true"  # Phase 1: prove the NSGs
    terraform apply -var="enable_victim_vms=true"         # Phase 2: the three VMs
    terraform apply -var="enable_nat_gateway=true"        # any session needing egress

The resource group is a data source, not a resource: it is created by hand in
Phase 0 and referencing it keeps `terraform destroy` away from the Sentinel
workspace that lives in it. That and every other divergence from the Blueprint
is recorded in `docs/deviations.md` — read it before "fixing" something that
looks wrong.

Next: `terraform plan` for Phase 1, reviewed before any apply.
