# SOC Lab on Azure

A home Security Operations Center lab on Microsoft Azure, built as a portfolio
project and run as a real detection-engineering exercise: stand up endpoints and
identity, wire their telemetry into Microsoft Sentinel, emulate adversary
techniques, and ship the detections **as code** — Sigma → KQL → Terraform-deployed
analytics rules, proven to fire on the attack data they were written for.

Built and documented phase by phase. Every phase has a plan (written first), a
build record, a test record and evidence under `docs/`. The interesting parts are
written down honestly — including what broke and what was deliberately cut.

## What this demonstrates
- **Infrastructure as code, with least privilege.** The whole lab is Terraform
  (azurerm), driven by an identity scoped to Contributor on a single resource
  group. Where that scope could not do something — register resource providers,
  read Cost Management — that is documented as a deliberate boundary, not widened
  away.
- **A telemetry pipeline as code.** Azure Monitor Agent + Data Collection Rules
  shipping Windows Security events, Sysmon and syslog into a Sentinel workspace;
  Sentinel onboarded through Terraform.
- **Adversary emulation** with native, living-off-the-land tradecraft — after
  Defender for Endpoint correctly blocked a known offensive framework.
- **Detection as code.** Sigma rules as source of truth, converted with pySigma,
  deployed as Sentinel scheduled analytics rules by Terraform, with a CI gate.
  Each rule validated against real attack telemetry.
- **Cost discipline.** No public IPs on VMs, every billable piece behind a flag,
  near-$0 when idle, and a teardown that leaves no bill behind.
- **Engineering judgement.** The repo keeps its mistakes: a service-tag comment
  that was wrong, a Bastion SKU that failed mid-project, a Kerberoast that
  defeated the textbook detection.

## Scope — what was built, what was cut
The lab was planned as eight phases. **Phases 0–4 were built and verified.**
Phases 5–7 were cut deliberately once the trial clock made the full ambition
unrealistic — scope control is a skill, and documenting the cut beats a silent
gap.

| Phase | Focus | Status |
| --- | --- | --- |
| 0 | Tenant, trials, cost guardrails | ✅ Built |
| 1 | Network as code + segmentation proof | ✅ Built |
| 2 | Endpoints, identity, telemetry pipeline | ✅ Built |
| 3 | Attack and detect | ✅ Built |
| 4 | Detection engineering (detections as code) | ✅ Built |
| 5 | Automate and respond (Logic Apps / SOAR) | ✂️ Cut |
| 6 | Network + OT (Malcolm, GRFICS) | ✂️ Cut |
| 7 | Second cloud + second SIEM (AWS, Splunk) | ✂️ Cut |

Full rationale in [docs/deviations.md](docs/deviations.md).

## Stack (what actually runs)
- **SIEM:** Microsoft Sentinel (KQL, scheduled analytics rules)
- **EDR:** Microsoft Defender for Endpoint (Defender for Servers Plan 2)
- **Identity:** Entra ID, an Active Directory domain (`soclab.local`)
- **Telemetry:** Azure Monitor Agent + Data Collection Rules (SecurityEvent, Sysmon, syslog)
- **Detection as code:** Sigma, pySigma (Kusto backend), GitHub Actions CI
- **Infrastructure as code:** Terraform (azurerm)
- **Access & egress:** Azure Bastion (Basic) and a NAT gateway — both session-only

Splunk, AWS, Logic Apps, Malcolm and GRFICS appear in older notes as the
eight-phase ambition; they were cut — see the scope table above.

## Architecture
One VNet, four private subnets, **no public IPs on any lab VM**. Diagram, subnets
and the full rule table: [docs/network-diagram.md](docs/network-diagram.md).

**Nothing in the lab can reach the `soc` subnet, and the attacker cannot reach the
SOC tools** — an attacker who fully owns a victim machine still cannot touch the
SIEM, the forensics tooling or the evidence.

That takes an explicit rule. Azure NSGs are **not** deny-by-default inside a
virtual network: every NSG carries `AllowVnetInBound` at priority 65000, which
permits all traffic between subnets of the same VNet, and this lab is one VNet.
Without `deny-vnet-inbound` at priority 4000 the segmentation would be a diagram,
not a control. Phase 1 proves it with a blocked-path test rather than asserting
it.

## Detections
Two standing Sentinel analytics rules, built from the techniques Phase 3 actually
produced telemetry for, deployed as Terraform
([`terraform/analytics.tf`](terraform/analytics.tf)) from Sigma source
([`detections/`](detections/)):

| Rule | ATT&CK | Signal |
| --- | --- | --- |
| Kerberoasting | T1558.003 | 4769 TGS for a user-account SPN, roast options; computer accounts and krbtgt excluded |
| Local admin added | T1136.001 | 4732 member added to the Administrators group |

Both verified firing on the real attack data. Full map, including the honest
gaps: [docs/attack-coverage.md](docs/attack-coverage.md).

## A few things that went wrong (and what they show)
- **The textbook Kerberoast detection would have missed the real attack.** The
  roast returned AES256, not RC4 — so a rule keyed on RC4 (`0x17`) sees nothing.
  The deployed rule keys on behaviour instead.
  [Phase 3 test record](docs/phase-3-attack/test.md).
- **Sentinel was never actually onboarded in Phase 0** — the portal implied it
  was. It surfaced in Phase 2 when `SecurityEvent` would not provision, and was
  fixed as code. [deviations item 19](docs/deviations.md).
- **The free Bastion (Developer SKU) failed service-side mid-project.** Diagnosed
  as an Azure outage (a server-side 500, healthy config) rather than a lab fault,
  and swapped to the Basic SKU behind a gated Terraform variable.
  [deviations item 20](docs/deviations.md).
- **Defender for Endpoint blocked the attack framework** and Tamper Protection
  resisted turning AV off — so Phase 3 used native tradecraft, which is both
  unblockable and more realistic. [deviations item 21](docs/deviations.md).
- **A code comment claimed `168.63.129.16` was outside the `VirtualNetwork` tag.
  It was not** — corrected, with the reasoning kept.
  [deviations item 12](docs/deviations.md).

## Cost
Designed to idle near **$0**: no VM public IPs, the VMs and NAT gateway gated
behind flags, VMs deallocated between sessions, and the Basic Bastion up only for
the final sprint. The whole lab ran comfortably inside the Azure **$200 free
credit** plus the Defender / E5 trials. The three VMs left running continuously
would be ~$10.70/day, which is exactly why they default off. Everything was torn
down before the credit expired — see Teardown.

## Repo layout
```
terraform/     the whole lab as code (network, VMs, telemetry, Bastion, analytics rules)
detections/    Sigma rules (source of truth), generated KQL, the pySigma pipeline, CI
docs/          per-phase plan / build / test records, evidence, deviations, diagrams
docs/wrap-up/  teardown + cancellation checklist
CLAUDE.md      the working brief and guardrails
```

## Reproduce it
See [docs/phase-0-foundation/plan.md](docs/phase-0-foundation/plan.md) onward, and
[docs/deviations.md](docs/deviations.md) for where this repo diverges from the
Blueprint and why.

1. Phase 0 is portal work: start the trials, create the `soc-lab` resource group,
   set the budget alert and the Log Analytics daily cap.
2. Copy `terraform/terraform.tfvars.example` to `terraform.tfvars` and fill in the
   Windows admin password and your SSH public key (it is gitignored).
3. From `terraform/`: `terraform init`, then `terraform plan` — read every line —
   then `terraform apply`.

Each phase builds only its own resources; the flags matter:

```
terraform apply                                       # Phase 1: network only
terraform apply -var="enable_segmentation_test=true"  # Phase 1: prove the NSG rules
terraform apply -var="enable_victim_vms=true" -var="enable_nat_gateway=true" -var="enable_domain_dns=true"   # Phase 2+
terraform apply -var="bastion_sku=Basic"              # dedicated Bastion if the Developer SKU is failing
```

Applying with fewer flags tears the optional, billable pieces back down — that is
the point: the NAT gateway and the VMs bill by the hour.

## Teardown
The real deliverable of the last day:
[docs/wrap-up/teardown-and-cancel.md](docs/wrap-up/teardown-and-cancel.md).
`terraform destroy`, delete the workspace and resource group, turn off the
Defender plans, cancel the trials, secret-scan the history, then publish.

> This repo drove a real Azure tenant. Review every `terraform plan` before
> applying. Never commit secrets. Deallocate VMs between sessions.
