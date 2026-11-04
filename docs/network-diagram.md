# Lab network

One VNet, four private subnets, no public IPs on lab VMs. Admin access is Azure
Bastion Developer in the browser; outbound access comes from a NAT gateway that
only exists during a lab session.

```mermaid
flowchart TB
    BAS["Azure Bastion Developer<br/>browser only, no public IP<br/>sources from 168.63.129.16"]

    subgraph VNET["soc-lab-vnet &nbsp;&nbsp; 10.30.0.0/16 &nbsp;&nbsp; East US 2"]
        SOC["<b>soc</b><br/>10.30.10.0/24<br/>Splunk, Velociraptor, AI runner"]
        VIC["<b>victims</b><br/>10.30.20.0/24<br/>DC01, SRV01, UBU01"]
        ATK["<b>attack</b><br/>10.30.30.0/24<br/>Kali, Atomic runner"]
        OT["<b>ot</b><br/>10.30.40.0/24<br/>Malcolm, GRFICS - Phase 6"]
    end

    NAT["NAT gateway<br/>session only, billed hourly"]
    NET(("Internet"))

    BAS -->|"22, 3389 - rule 100"| SOC
    BAS -->|"22, 3389 - rule 100"| VIC
    BAS -->|"22, 3389 - rule 100"| ATK
    BAS -->|"22, 3389 - rule 100"| OT

    ATK -->|"all - rule 200, attacks"| VIC
    VIC -->|"all - rule 210, Active Directory"| VIC
    VIC -->|"all - rule 220, C2 callbacks"| ATK

    ATK -. "DENIED - rule 4000" .-> SOC
    VIC -. "DENIED - rule 4000" .-> SOC
    OT  -. "DENIED - rule 4000" .-> SOC

    SOC --> NAT
    VIC --> NAT
    ATK --> NAT
    OT --> NAT
    NAT --> NET
```

## Subnets

| Subnet | CIDR | What lives there | Phase |
| --- | --- | --- | --- |
| `soc` | 10.30.10.0/24 | Tools VM: Splunk, Velociraptor, the AI runner | 6-7 |
| `victims` | 10.30.20.0/24 | DC01, SRV01, UBU01 | 2 |
| `attack` | 10.30.30.0/24 | Kali and the Atomic test runner | 3 |
| `ot` | 10.30.40.0/24 | Malcolm sensor and GRFICS | 6 |

Every subnet is created with `default_outbound_access_enabled = false`, so a VM
has no route out until the NAT gateway is attached.

## NSG rules, per subnet

| Priority | Name | From | To | Ports | Why |
| --- | --- | --- | --- | --- | --- |
| 100 | `allow-bastion-rdp-ssh` | 168.63.129.16 | all four | 22, 3389 | admin access |
| 200 | `allow-attack-to-victims` | attack | victims | all | attacks |
| 210 | `allow-victims-to-victims` | victims | victims | all | Active Directory |
| 220 | `allow-victims-to-attack` | victims | attack | all | reverse shells, C2 |
| 4000 | `deny-vnet-inbound` | VirtualNetwork | all four | all | everything else |

Rules are evaluated lowest number first and stop at the first match, so the
allows at 100-220 take effect before the deny at 4000.

## Why the deny rule is the whole point

Azure NSGs are **not** deny-by-default inside a virtual network. Every NSG ships
with a built-in `AllowVnetInBound` rule at priority 65000 that permits all
traffic between subnets of the same VNet, and this lab is a single VNet - Bastion
Developer has no VNet peering, so it has to be.

That means the four allow rules above would be decoration on their own. Nothing
would be blocked, `attack` could reach `soc`, and the segmentation would exist
only as a diagram. `deny-vnet-inbound` at priority 4000 is what turns the diagram
into a control.

Platform traffic is unaffected: 168.63.129.16 and the Azure load balancer health
probes are not part of the `VirtualNetwork` service tag. Outbound is left alone
so agents can still reach Azure through the NAT gateway.

## What is deliberately blocked

**Nothing in the lab can reach the `soc` subnet, and the attacker cannot reach
the SOC tools.** That is the segmentation decision this lab is built on: an
attacker who fully owns a victim machine still cannot touch the SIEM, the
forensics tooling or the evidence. It is the same reasoning behind keeping
security tooling off the user network in a real environment.

Also blocked, for now: `ot` to and from everything except Bastion, which keeps
the Phase 6 subnet from being an open flank while it sits empty.

Phase 1 proves this rather than asserting it - see
`terraform/segmentation-test.tf` and the Phase 1 test record.
