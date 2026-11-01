# Runbook: Phase 0 and 1 — Azure setup

Follow these steps in order. Do not substitute other tools or regions. If a step
fails or is unclear, stop and ask. By the end you have a locked-down tenant with
all trials started, a private lab network built from Terraform, and Bastion
access. This should cost $0 against the $200 credit.

## Before you start
- Region: East US 2 (eastus2). It has Bastion Developer and the VNet TAP preview.
- Account email: a personal address you will keep for years (the E5 trial makes a
  new tenant tied to this login).
- A real credit card for identity verification.
- Learn Sentinel in the Defender portal from day one; the Azure portal experience
  for Sentinel is no longer supported after 2027-03-31 (Microsoft moved this date
  out from the earlier 2026 announcement; verified 2026-10-31).

## Step 1: Tenant and trials (do all in one week so the 30-day clocks overlap)
1. Create the Azure free account (azure.microsoft.com). $200 credit for 30 days.
2. Start a Microsoft 365 E5 trial (25 licenses, one month): gives Entra ID P2 and
   the Defender suite. Assign yourself a license.
3. In the Defender portal, create a Microsoft Sentinel workspace. First 10 GB/day
   is free for 31 days.
4. In Defender for Cloud, enable the 30-day trial and turn on Defender for Servers
   Plan 2 on the subscription.
5. Upgrade the Azure account to pay as you go within the 30 days (the remaining
   credit still runs the full 30 days).

## Step 2: Lock down the account
1. Turn on MFA for your admin account; store recovery codes.
2. Create a resource group named `soc-lab`. Everything lab goes here.
3. Create a separate working account or service principal for Terraform, scoped to
   the `soc-lab` resource group with Contributor, not the Global Admin you signed
   up with.
4. Keep Global Administrator for emergencies; do daily work as Security Operator or
   Security Reader in the Defender portal.

## Step 3: Budget and daily cap
1. Cost Management > Budgets > Create: scope `soc-lab`, monthly, amount $80, alerts
   at 50% actual and 100% forecast. (Budgets only email; they do not stop spend.)
2. In the Sentinel workspace, set a Log Analytics daily cap (e.g. 1 GB/day) so a
   noisy source cannot blow the month.

## Step 4: Laptop tooling and the repo
Install: Git + a GitHub account, Terraform, the Azure CLI (`az login`), and an SSH
key pair (`ssh-keygen -t ed25519 -C soc-lab`). This repo IS the project repo; keep
`.gitignore` as-is so tfstate, tfvars and keys are never committed.

## Step 5: Network design (already coded in terraform/)
One VNet, 10.30.0.0/16, four private subnets: soc (10.30.10.0/24), victims
(10.30.20.0/24), attack (10.30.30.0/24), ot (10.30.40.0/24). No public IPs. New
subnets are private by default (nat.tf sets this explicitly, because the azurerm
provider would otherwise default it back on), so a NAT gateway gives agents
outbound access. It is created only for lab sessions, since it bills hourly even
when idle:

    terraform apply -var="enable_nat_gateway=true"    # lab session
    terraform apply                                    # session over

Turn it on before Phase 2 or the VMs will build but never onboard. Bastion
Developer is the only way in.

NSG rules, enforced per subnet. Note what "everything else denied" takes: every
NSG ships with AllowVnetInBound at priority 65000, which permits all traffic
between subnets of the same VNet. Because the whole lab is one VNet, the allow
rules below only mean something alongside an explicit deny. nsg.tf carries one
(`deny-vnet-inbound`, priority 4000) and that is what blocks attack -> soc:
- Bastion platform (168.63.129.16) -> all lab subnets, ports 22 and 3389.
- victims -> victims, all (Active Directory).
- attack -> victims, all (attacks).
- victims -> attack, all (reverse shells, C2).
- all -> internet via NAT, outbound only.

Deliberately blocked: nothing reaches the soc subnet, and the attacker cannot
reach the SOC tools. Record this reasoning in the README.

## Step 6: Build it with Terraform
From `terraform/`:
1. `terraform init`
2. `terraform plan` — READ every line. This is where mistakes are caught.
3. Only after I approve the plan: `terraform apply`.
nsg.tf now carries the whole table above (victims->victims, attack->victims and
victims->attack) plus the explicit `deny-vnet-inbound` rule that makes the
segmentation real, and an NSG on the ot subnet so it is not an open flank while
it sits empty. The old soc->soc TODO was dropped: the Blueprint's table has no
such row and its subnet table puts a single tools VM in soc, so there is no
intra-subnet traffic to allow. Commit everything except the files in
`.gitignore`.

Both of the old open questions are now settled against current docs (checked
2026-10-31): the Developer SKU takes `virtual_network_id` and no
`ip_configuration`, which is what bastion.tf does, and Microsoft's SKU
comparison lists East US 2 as a supported Developer region. Subscription-level
availability is still yours to confirm at apply time.

One thing is genuinely unverifiable until the first connection: Microsoft
documents the target-subnet RDP/SSH rule only for the dedicated SKUs, and
publishes no source address for Developer. The Blueprint's 168.63.129.16 is the
best answer and is what nsg.tf uses, via `var.bastion_source_prefix` so it can
be widened without editing rules. Treat the first Bastion connection as the
test and record what worked.

## Step 7: Reach the VMs
Bastion Developer is free, one VM at a time, no VNet peering (hence one VNet). In
the portal, open a VM > Connect > Bastion; RDP to Windows and SSH to Linux work in
the browser. Note the trap: Bastion Developer sources from 168.63.129.16, not a
Bastion subnet, so the NSG rule for 22/3389 must allow that address (it does).

## What to document (into docs/phase-0-foundation/ and docs/phase-1-network/)
- Trials: a screenshot of each with its start date.
- Lockdown: the resource group, the group/role assignment, MFA on (no secrets).
- Budget and cap: screenshots of the alert rules and the daily cap value.
- Tooling: `terraform version`, `az version`, the repo URL.
- Network: the subnet/NSG tables and a network diagram.
- Terraform: the `plan` output, the apply result, the committed .tf files.
- Bastion: a successful connection and a blocked subnet-to-subnet test.

## Checkpoint
- [ ] All four trials started the same week
- [ ] Budget alert and Log Analytics daily cap set
- [ ] `terraform plan` reports no changes after apply
- [ ] You can reach a test VM through Bastion; a blocked path is refused
- [ ] Diagram, Terraform and README pushed; nothing from .gitignore committed

## Common pitfalls
- Trials started in different weeks -> month one stops being free. Start together.
- Shutting down from the guest OS does not deallocate -> use `az vm deallocate`.
- Ingestion with no cap -> set the daily cap and filter data collection rules.
- Building outside the `soc-lab` resource group -> budget and cleanup miss it.
- Losing Terraform state -> it is local and gitignored; back it up or use an Azure
  Storage backend later.
