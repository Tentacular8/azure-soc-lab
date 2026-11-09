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
2. Create the resource group `soc-lab` (Azure portal, region East US 2). It is
   listed under Step 2 in the Blueprint, but the workspace below and the budget
   in Step 3 both need it to exist first, so make it now. Azure treats the name
   case-insensitively and preserves what you type.
3. Start a Microsoft 365 E5 trial (25 licenses, one month): gives Entra ID P2 and
   the Defender suite. Assign yourself a license.
4. Create the Log Analytics workspace in the AZURE portal (Log Analytics
   workspaces > Create) into `soc-lab`, region East US 2, pricing tier
   pay-as-you-go (`pergb2018`) — not a commitment tier. Then enable Microsoft
   Sentinel on it: Azure portal > Microsoft Sentinel > Create > select the
   workspace. First 10 GB/day is free for 31 days.
   The DEFENDER portal cannot create a workspace; it only connects one that
   already has Sentinel enabled. Since 1 July 2025 the first workspace in a new
   tenant is connected to the Defender portal automatically, so there is often
   nothing to do there — check whether Microsoft Sentinel is already in the left
   nav before hunting for System > Settings > Microsoft Sentinel > Connect a
   workspace. Let the portal finish loading before you judge: a half-loaded page
   shows a Sentinel nav entry that is not real.
5. In Defender for Cloud, enable the 30-day trial and turn on Defender for Servers
   Plan 2 on the subscription. Both plans carry Defender for Endpoint Plan 2
   capabilities including EDR; Plan 2 is required here for the 500 MB/node/day
   free ingestion benefit the cost model depends on, plus just-in-time VM access.
6. Upgrade the Azure account to pay as you go within the 30 days (the remaining
   credit still runs the full 30 days). Without it the subscription is DISABLED
   at day 30 and the resources are eventually deleted.

## Step 2: Lock down the account
1. Turn on MFA for your admin account; store recovery codes.
2. The `soc-lab` resource group already exists from Step 1.2. Everything lab
   goes in it — the budget and the cleanup both scope to it.
3. Create a separate working account or service principal for Terraform, scoped to
   the `soc-lab` resource group with Contributor, not the Global Admin you signed
   up with. Two steps in two places: Entra ID > Users > New user > Create new user
   (a Member, not an invited guest), then the RESOURCE GROUP > Access control
   (IAM) > Add role assignment > Contributor. Directory membership alone grants no
   access to any Azure resource.
   When you sign in as it later, use the WORK sign-in, not the personal Microsoft
   account one — a work UPN entered on the personal path is rejected with "that
   Microsoft account doesn't exist", which reads like the account is missing.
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
subnets are private by default (network.tf sets this explicitly, because the azurerm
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

## Step 5b: Register the resource providers (admin account)
A brand-new subscription has most resource providers NOT registered, and
registering one is a subscription-level action. The Terraform identity is
Contributor on `soc-lab` only, so it cannot do it — by default azurerm tries to
register providers on every plan and fails with 403 AuthorizationFailed on
namespaces the lab does not even use.

providers.tf sets `resource_provider_registrations = "none"` so Terraform stops
trying. Register what the lab needs once, signed in as your ADMIN account:

    az login                                              # admin, not Terraform
    az provider register --namespace Microsoft.Network    # Phase 1
    az provider register --namespace Microsoft.Compute    # Phase 2
    az provider register --namespace Microsoft.SecurityInsights
    az provider register --namespace microsoft.insights   # Phase 2, DCRs

Registration takes a few minutes. Check with:

    az provider show --namespace Microsoft.Network --query registrationState -o tsv

Then `az login` back as the Terraform account before running plan. This is
least privilege behaving correctly: the scoped identity cannot make
subscription-wide changes, so the subscription-wide change is made deliberately,
once, by someone who can.

## Step 6: Build it with Terraform
From `terraform/`:
1. `terraform init`
2. `terraform plan` — READ every line. This is where mistakes are caught.
3. Only after I approve the plan: `terraform apply`.

Phase 1 builds the NETWORK ONLY. The VMs in vms.tf are Phase 2 and are gated off
by default, so a plain apply here is the ~$0 build this phase's plan promises:

    terraform apply                                       # Phase 1: network only
    terraform apply -var="enable_segmentation_test=true"  # Step 8, then off again
    terraform apply -var="enable_victim_vms=true"         # Phase 2, not now

The resource group is NOT created by Terraform. It is the one you made by hand in
Step 2, referenced with a data source, so `terraform destroy` cannot take the
Sentinel workspace with it. See docs/deviations.md.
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

Microsoft documents the target-subnet RDP/SSH rule only for the dedicated SKUs
and publishes no source address for Developer, so the Blueprint's 168.63.129.16
was a best guess until something observed it. nsg.tf uses it via
`var.bastion_source_prefix` so it can be widened without editing rules.

SETTLED 2026-11-09: it is correct. Both test VMs logged the Bastion session as
`Last login ... from 168.63.129.16`, so allow rule 100 matches a real address
and neither the `AzureLoadBalancer` nor the `VirtualNetwork` fallback was
needed. Evidence in docs/phase-1-network/evidence/phase1-04 and -05. This is
the better kind of answer: the lab observed it rather than citing it.

## Step 7: Reach the VMs
Bastion Developer is free, one VM at a time, no VNet peering (hence one VNet). In
the portal, open a VM > Connect > Bastion; RDP to Windows and SSH to Linux work in
the browser. Note the trap: Bastion Developer sources from 168.63.129.16, not a
Bastion subnet, so the NSG rule for 22/3389 must allow that address (it does).

## Step 8: Prove the segmentation
Asserting that `attack` cannot reach `soc` is not evidence. Two throwaway VMs
prove it. They were meant to be B1s, which the free account covers for 12
months, but that size is unavailable to this subscription - they are
`Standard_D2als_v7` instead, about 16 cents for an hour's testing. Destroy them
as soon as the test is captured.

1. `terraform apply -var="enable_segmentation_test=true"`
2. `terraform output segmentation_test_ips` — note both private IPs.
3. Bastion into `test-attack`. That connection succeeding is the POSITIVE test:
   rule 100 works, and it is the first live proof of var.bastion_source_prefix.
4. From `test-attack`, probe the soc VM's SSH port. Do NOT reach for `nc`: the
   Ubuntu minimal image does not ship netcat, and `command not found` is not a
   test result. Bash can open the socket itself:

       timeout 5 bash -c "cat < /dev/null > /dev/tcp/<test-soc ip>/22"; echo "exit: $?"

   It must HANG for the full five seconds and then exit non-zero. That is the
   NEGATIVE test and the hang is the pass — without deny-vnet-inbound at 4000
   the built-in AllowVnetInBound at 65000 would let it straight through.

   Read the failure mode carefully. A hang means packets were dropped, which is
   what an NSG deny does. An instant "connection refused" would mean the packets
   ARRIVED and nothing was listening — a working path and a broken test.
5. Repeat in reverse from `test-soc` to `test-attack`. Both directions matter:
   soc → attack has no allow rule either, so if only one side is blocked the
   rules are not doing what the diagram claims. Bastion Developer takes one VM
   at a time, so disconnect before switching.
6. Screenshot both Bastion connections and both blocked probes with their exit
   codes into docs/phase-1-network/evidence/.
7. `terraform apply` — no flag. The flag defaults to false, so dropping it is
   what plans the destroy; it removes the two VMs and their two NICs and nothing
   else. Run it from `terraform/` — anywhere else there is no configuration for
   Terraform to compare the state against, which is the likely explanation if
   apply tells you to use `terraform destroy` instead. Do NOT use
   `terraform destroy`: it targets everything in state, which is the whole
   Phase 1 network, Bastion included.
8. Confirm the money stopped: `az vm list -g SOC-Lab -o tsv` and
   `az disk list -g SOC-Lab -o tsv` must both come back empty. Deleting a VM can
   leave an orphaned OS disk behind, and an orphaned disk still bills.

If step 3 fails, the Bastion source address is wrong rather than the lab: widen
`var.bastion_source_prefix` (try "AzureLoadBalancer", then "VirtualNetwork" as a
temporary diagnostic) and record what actually worked in the build record.

## Back up the Terraform state
`terraform.tfstate` lives on your laptop, is gitignored, and is the only record
of what Terraform built. Losing it means Terraform no longer knows about the
resources and cannot destroy them. Copy it somewhere off the machine after each
apply, or move to an Azure Storage backend as a later improvement.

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
