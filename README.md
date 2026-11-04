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

## Network and segmentation
One VNet, four private subnets, no public IPs on any lab VM. Admin access is
Azure Bastion Developer in the browser; outbound access comes from a NAT gateway
that only exists during a session. Full diagram and rule table:
[docs/network-diagram.md](docs/network-diagram.md).

**Nothing in the lab can reach the `soc` subnet, and the attacker cannot reach
the SOC tools.** An attacker who fully owns a victim machine still cannot touch
the SIEM, the forensics tooling or the evidence.

That takes an explicit rule. Azure NSGs are not deny-by-default inside a VNet:
every NSG carries `AllowVnetInBound` at priority 65000, which permits all
traffic between subnets of the same VNet, and this lab is one VNet. Without the
`deny-vnet-inbound` rule at priority 4000 the segmentation would be a diagram
rather than a control. Phase 1 proves it with a blocked-path test instead of
asserting it.

## Getting started
See `CLAUDE.md` for the full brief and guardrails, and
[docs/deviations.md](docs/deviations.md) for where this repo diverges from the
Blueprint and why.

1. Phase 0 is portal work: start the trials, create the `soc-lab` resource
   group, set the budget alert and the Log Analytics daily cap.
2. Copy `terraform/terraform.tfvars.example` to `terraform.tfvars` and fill in
   the Windows admin password and your SSH public key. It is gitignored.
3. From `terraform/`: `terraform init`, then `terraform plan` and read every
   line, then `terraform apply`.

Each phase builds only its own resources, so the flags matter:

```
terraform apply                                          # Phase 1: network only
terraform apply -var="enable_segmentation_test=true"     # Phase 1: prove the NSG rules
terraform apply -var="enable_victim_vms=true"            # Phase 2: DC01, SRV01, UBU01
terraform apply -var="enable_nat_gateway=true"           # any session needing egress
```

Applying with no flags tears the optional pieces back down, which is the point:
the NAT gateway and the VMs bill by the hour.

> This repo drives a real Azure tenant. Review every `terraform plan` before
> applying. Never commit secrets. Deallocate VMs between sessions.
