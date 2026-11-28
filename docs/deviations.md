# Deviations from the Blueprint

`CLAUDE.md` says the Blueprint artifact wins when this repo disagrees with it.
Every place this repo does something different is listed here with the reason,
so a divergence reads as a decision rather than a mistake. Several exist because
the Blueprint contradicts itself or predates a provider behaviour.

## 1. The resource group is referenced, not created

**Blueprint:** its Step 6 sample declares `resource "azurerm_resource_group"`.
**Here:** `network.tf` uses `data "azurerm_resource_group"`.

The Blueprint's own Step 2.2 has you create `soc-lab` by hand in the portal, so
its Step 6 code contradicts its Step 2. Declaring it as a resource also fails on
apply once the group exists, and would put the Sentinel workspace inside
`terraform destroy`'s blast radius - destroying the group destroys everything in
it. Referencing it fixes both.

## 2. No AzureBastionSubnet

**Blueprint:** its `bastion.tf` sample creates `AzureBastionSubnet` at
`10.30.1.0/26`.
**Here:** no such subnet.

The Blueprint's own Step 7 says Bastion Developer "needs no bastion subnet of
its own". Microsoft's SKU comparison agrees: Developer is shared infrastructure
and takes `virtual_network_id` with no subnet and no public IP. The sample code
is left over from the dedicated SKUs.

## 3. `default_outbound_access_enabled = false` is set explicitly

**Blueprint:** "New subnets are private by default."
**Here:** `network.tf` sets the argument explicitly on every subnet.

Azure retired default outbound access for API versions after 2026-03-31, but the
azurerm provider still defaults this argument to `true`. Relying on the platform
default would hand every lab VM Azure's implicit outbound address - the opposite
of "no public IPs, egress through NAT".

## 4. An explicit deny rule enforces the segmentation

**Blueprint:** an NSG table followed by "everything else denied".
**Here:** `nsg.tf` adds `deny-vnet-inbound` at priority 4000 on all four NSGs.

NSGs are not deny-by-default inside a VNet. Every NSG ships with
`AllowVnetInBound` at 65000, which permits all traffic between subnets of the
same VNet - and this lab is one VNet. Without the override the allow rules are
decoration and `attack -> soc` is open. The Phase 1 segmentation test is what
proves the difference.

## 5. The repo is private, and named `azure-soc-lab`

**Blueprint:** "Create a public GitHub repo (`soc-lab`)."
**Here:** private, `Tentacular8/azure-soc-lab`.

Evidence screenshots carry tenant IDs, subscription IDs and sign-in addresses,
and git history is permanent - a public repo that was briefly wrong cannot be
un-published. The wrap-up phase makes it public deliberately, which is the point
at which the Blueprint's instruction applies. The name is more descriptive for a
portfolio piece; renaming on GitHub leaves a redirect.

## 6. Phase gates on the VMs (an addition)

Not in the Blueprint. `enable_victim_vms` and `enable_segmentation_test` default
to false so each phase's apply builds only what that phase's plan promises.
Without them a Phase 1 apply silently builds three billable VMs against a plan
that says "~$0, no VMs yet". Same pattern the Blueprint already uses for the NAT
gateway.

## 7. Two throwaway segmentation-test VMs (an addition)

Not in the Blueprint, though its teardown note refers to "the VMs you created
for the segmentation test" - which nothing in it creates. The Phase 1 checkpoint
cannot be met without them: all three victims share one subnet and so cannot
demonstrate a blocked path between subnets. See `terraform/segmentation-test.tf`.

## 8. `.terraform.lock.hcl` is committed

**Blueprint:** its `.gitignore` sample does not mention it.
**Here:** committed, and `.gitignore` says so explicitly.

The lock file pins the provider version so a fresh clone resolves the same
build. Terraform's own `init` output asks for it to be in version control.

## 9. No `soc -> soc` NSG rule

An old TODO in `nsg.tf` asked for one. The Blueprint's segmentation table has no
such row, and its subnet table puts a single tools VM in `soc`, so there is no
intra-subnet traffic to allow. If `soc` ever gets a second VM, add it at
priority 230.

## 10. Terraform does not register resource providers

**Blueprint:** its provider block is just `provider "azurerm" { features {} }`.
**Here:** `providers.tf` adds `resource_provider_registrations = "none"`.

By default azurerm registers resource providers at subscription scope on every
plan. The Terraform identity is Contributor on `soc-lab` only, so it has no
`*/register/action` at subscription scope and every plan failed with 403
AuthorizationFailed — on namespaces the lab never uses. Registration is a
subscription-level action that belongs to the admin account, done once in
Phase 0-1 Step 5b. The Blueprint never hits this because it does not test its
sample against a least-privilege identity.

## 11. VM sizes are v7, not B-series

**Blueprint:** DC01 and SRV01 on `Standard_B2ms`, UBU01 on `Standard_B2s`.
**Here:** `Standard_D2as_v7` and `Standard_D2als_v7`.

Not a preference. `terraform apply` failed with
`SkuNotAvailable: Standard_B1s is currently not available in location eastus2`,
and the SKU catalogue shows the classic B-series missing entirely from
**eastus2, eastus and centralus**, with every v2 B-series SKU reporting
`NotAvailableForSubscription`. It is a subscription-level restriction, not a
regional one, so changing region would have cost a working Bastion Developer
deployment and landed on the same wall. Three regions is a sample, not a proof,
but with a subscription-level reason code it was not worth more of the trial
window.

| Was | Now | vCPU | RAM | Price |
| --- | --- | --- | --- | --- |
| B2ms | `Standard_D2as_v7` | 2 | 8 GB | $0.1830/hr Windows |
| B2s | `Standard_D2als_v7` | 2 | 4 GB | $0.0804/hr Linux |
| B1s (test VMs) | `Standard_D2als_v7` | 2 | 4 GB | $0.0804/hr |

Specs match exactly for the three lab VMs; nothing is downgraded. Two things do
change:

- **Windows compute roughly doubles.** The Blueprint budgeted $0.0912/hr for
  Windows; D2as_v7 is $0.1830. At 40 lab hours that is about $18 of compute
  rather than $9, still inside the $80 budget.
- **The idle characteristic is gone.** B-series accrues burst credits when quiet;
  D-series bills full rate for every hour it exists. All three running
  continuously is about $10.70 a day, which would exhaust the $200 credit in
  under three weeks. Deallocating between sessions stops being good hygiene and
  becomes the control that keeps the lab affordable.

The test VMs also lose their free-tier justification: the free account covers
750 hours a month of B1s, which this subscription cannot create. There is no
1-vCPU size in what remains, so they are 2 vCPU and cost about 16 cents for an
hour's testing.

## 12. Azure's warning on `deny-vnet-inbound` is accepted deliberately

The portal shows a warning icon on rule 4000 with two messages:

> This rule denies traffic from AzureLoadBalancer and may affect virtual
> machine connectivity...

> This rule denies virtual network access...

Both are accurate descriptions of what the rule does, and both are accepted.

The second one is the entire point of the phase. Denying virtual network
access is the control; Azure has no way to know it was asked for.

The first one is the interesting half, and it corrected a wrong comment in
nsg.tf. Microsoft's service-tag reference defines `VirtualNetwork` to include
"the virtual IP address of the host" - 168.63.129.16, the same address the
`AzureLoadBalancer` tag resolves to. The deny at 4000 therefore does cover the
platform address, and sits above `AllowAzureLoadBalancerInBound` at 65001.
nsg.tf had claimed the opposite.

It changes nothing in practice here:

- Bastion connects because rule 100 allows 22/3389 from that address first.
  Proven live in phase1-04 and phase1-05, not assumed.
- Health probes are the other inbound use of the address and this lab has no
  load balancer. Microsoft's note on the tag says plainly: "If you're not
  using Azure Load Balancer, you can override this rule."
- DNS, DHCP, IMDS and the guest agent are VM-initiated. NSGs are stateful, so
  the replies ride the outbound flow and never meet an inbound rule.

Add a load balancer later and its probes will be denied. The fix then is an
allow from the `AzureLoadBalancer` tag at a priority below 4000, not a weaker
deny.

Worth noting what the warning does NOT mean: the allows at 100-220 are
unaffected. Lower number wins in Azure, so they are evaluated before 4000 and
still match. Only Azure's own built-ins at 65000 and 65001 are shadowed, which
is what the rule was written to do.

## 13. DC01 has a static private IP; the VNet has a DNS flag

Not in the Blueprint, which never mentions DNS. Without it the Phase 2 domain
join cannot work: a join resolves the domain's SRV records first, and only a
promoted DC01 can answer for soclab.local.

`var.dc01_private_ip` (10.30.20.10) fixes DC01's address so the VNet setting
has something stable to name. `var.enable_domain_dns` is separate and off by
default because of ordering - a DC pointed at itself before promotion cannot
resolve anything, so the flag goes on after dcpromo, not before.

An assumption worth recording because it was nearly written down as fact:
deallocating a VM does NOT move its dynamic private address. Microsoft's
private IP documentation lists the release conditions as the NIC being deleted,
moved to another subnet, or switched to static. Stop/deallocate is not among
them. DC01 is static for the sake of the DNS setting, not to survive a stop.

## 14. Auto-shutdown schedules (an addition)

Not in the Blueprint. Three VMs left running are about $10.70 a day, and the
budget alert cannot catch that - Cost Management lags 8-24 hours, so a weekend
is gone before the mail arrives.

`shutdown.tf` adds Azure auto-shutdown at 23:00 Eastern. It deallocates, which
is the only thing that stops compute billing; a guest-OS shutdown does not.

`var.enable_auto_shutdown` DEFAULTS TO TRUE, which is the opposite of every
other flag in this lab. The asymmetry is the point: the other flags default off
because switching them on costs money, and this one defaults on because
switching it off costs money. It needs `Microsoft.DevTestLab` registered.

Storage is unaffected - roughly $24/month for the three disks whether they run
or not. Only destroying the VMs removes that.

## 15. Phases 5, 6 and 7 cut

Decided 2026-11-25 against the trial deadline. Automate-and-respond, network/OT
and second-cloud/second-SIEM are not attempted. See `docs/finish-plan.md` for
the reasoning and what replaces them: a finished Phases 0-4 and a real wrap-up.

A scope cut recorded with its reasoning is a different artefact from a project
that quietly stopped. This is the former.

## 16. No Kali attacker VM in Phase 3

The Blueprint puts a Kali attacker VM in the `attack` subnet, but never gave it
Terraform or a phase - it was one of the "Still open" items below from the
start. Phase 3 runs Atomic Red Team locally on SRV01 and Kerberoasts from SRV01
against the weak service account instead.

The telemetry is the same: Sysmon and Defender see the technique wherever it is
executed. What is lost is the lateral-movement path across subnets, which Phase
1 already proved works at the network layer and which nothing in Phases 3-4
depends on. What is gained is an hour of build time and a VM's hourly cost in a
week that does not have either to spare.

The `attack` subnet and its NSG rules stay built. They are proven and unused,
which is stated rather than hidden.

## 17. Sentinel analytics rules by Terraform, not Sentinel Repositories

The Blueprint names Sentinel Repositories for Phase 4. Two reasons not to.

Connecting a repository to Sentinel needs Owner on the subscription. The
Terraform identity is Contributor on one resource group, and widening it to
satisfy a convenience feature would undo the least-privilege design Phase 0
spent real effort establishing - the same design that correctly refused to
register resource providers and to read Cost Management.

The lab is also already entirely Terraform-driven. Adding a second,
portal-based deployment path for one artefact type makes the repo less
coherent, not more capable. Sigma stays the source of truth, `sigma-cli`
converts, Terraform deploys, CI checks the conversion.

## 18. Telemetry entirely as code (after a long detour)

`dcr.tf` collects Sysmon (Windows) and syslog (Linux) as code - AMA plus a DCR
per feed. Windows Security events go through the portal "Windows Security Events
via AMA" connector instead.

This landed on after a wrong turn worth keeping, because it is a real
least-privilege lesson. The sequence 2026-11-25:

1. Original plan: SecurityEvent via the portal connector, because its
   Microsoft-SecurityEvent stream triggers the Defender for Servers P2 free
   500 MB benefit.
2. The Defender portal showed device-specific AMA connectors as deprecated, so
   the plan changed to pull SecurityEvent into code with the same stream.
3. The apply failed: `InvalidOutputTable - Table for output stream
   'Microsoft-SecurityEvent' is not available ... ensure that the table exists
   before creating the rule`. The SecurityEvent table only exists once the
   Security/SecurityInsights solution is active, and activating that solution
   needs the `Microsoft.OperationsManagement` provider registered - a
   subscription-scope action the RG-scoped Terraform identity cannot do.
4. So SecurityEvent went back to the portal connector, which provisions the
   table, the solution and the DCR together. Deprecated or not, it still works
   (the Sentinel deprecation guidance confirms data keeps flowing).

RESOLVED: SecurityEvent is in code too. The real blocker was not the portal vs
code question at all - it was that the workspace was never onboarded to Sentinel
(item 19). The "needs the Security/SecurityInsights solution" error was Sentinel
itself being absent. Once the admin registered Microsoft.OperationsManagement
and sentinel.tf onboarded the workspace, the SecurityInsights solution went
active, the SecurityEvent table appeared, and the Terraform DCR with
streams = ["Microsoft-SecurityEvent"] applied cleanly.

So all three feeds - SecurityEvent, Sysmon, syslog - are code. The portal
connector is not used. What this cost was time, and what it bought was finding
the Phase 0 Sentinel gap now instead of in Phase 4. What stays manual is only
Entra tenant diagnostics and the subscription Azure Activity connector, which
the RG-scoped identity genuinely cannot reach.

## 19. Sentinel was not actually onboarded in Phase 0

Found 2026-11-25. Phase 0's build record lists Microsoft Sentinel as enabled on
the workspace, because the Defender portal showed a Sentinel experience. But the
ARM onboarding resource never existed: `Microsoft.SecurityInsights` APIs
returned "Microsoft Sentinel was not found on the workspace".

Enabling Sentinel through the Defender portal did not create the classic
onboarding state, and everything SecurityInsights-gated silently did nothing -
the SecurityEvent table would not provision, Content Hub solutions had nothing
to attach to, and the Phase 4 analytics rules would have failed identically. It
surfaced here only because the Security events feed forced the issue.

`sentinel.tf` onboards it as code (`azurerm_sentinel_log_analytics_workspace_onboarding`).
That apply then hit the familiar least-privilege wall: onboarding touches the
`Microsoft.OperationsManagement` namespace, which was not registered, and
registering a provider is subscription scope. So the admin registers
`Microsoft.OperationsManagement` once, then the onboarding applies.

Lesson, and it is the Phase 0 lesson again: the portal implying a thing is on is
not proof it is on. The authoritative check is the ARM API. The portal UI misled
us about Sentinel exactly as it did about the workspace list in Phase 0.

## 20. Bastion switched Developer -> Basic after a Developer-SKU outage

Found 2026-11-28, on the Phase 3 resume. Every VM began returning "error in
requesting a session / HTTP request timed out" and, intermittently, "Internal
server error while requesting session" from Bastion. The lab config was proven
healthy first: all three VMs running, agents Ready, the VNet and subnets
Succeeded, and rule 100 allowing the Bastion source ahead of the 4000 deny.

The cause was service-side in the Developer SKU's shared broker, not the lab.
The decisive tell was the "Internal server error" variant - a server-generated
HTTP 500, which the client cannot cause, so the fault was provably on Azure's
side. Resource Health read "Unknown", no Service Health incident was published
(normal for the free tier), and recreating the Developer host did not help. The
exact error is a documented, recurring Developer-SKU failure mode across regions
and dates, which Microsoft resolves by moving to a dedicated SKU.

A first wrong turn is worth recording: the NAT gateway had been re-added to the
subnets the same day, so it looked like the trigger. It was not - Microsoft's own
NAT-gateway quickstart pairs a Developer Bastion with a NAT gateway, and NAT and
Bastion had coexisted through all of Phase 2. Recreating the Bastion on that
theory changed nothing, which is what redirected the diagnosis to the shared
broker.

`bastion.tf` now selects the SKU through `var.bastion_sku` (default still
"Developer", so item 2 holds for the idle default). "Basic" builds a dedicated
host with its own `AzureBastionSubnet` (10.30.250.0/26) and public IP, and
`local.bastion_nsg_source` moves rule 100's source from the platform IP to that
subnet. Basic bills ~$0.19/hour for as long as it exists - a Bastion cannot be
deallocated, only deleted - so it is opt-in per session and goes into the 11/30
teardown with everything else.

Lesson: when a managed service fails, separate "my config is wrong" from "the
platform is down" before spending. Here the error text itself (a server 500) and
the healthy-config evidence settled it, and a free wait confirmed the shared tier
would not self-heal in time.

## 21. Phase 3 used native tradecraft, not Atomic Red Team

**Planned:** install Atomic Red Team on SRV01 and run its atomics.
**Here:** native, living-off-the-land commands (net.exe for account creation, a
PowerShell Kerberos ticket request for the roast) instead.

Defender for Endpoint (AMSI) blocked the Atomic Red Team installer as malicious,
and Tamper Protection - on by default with Defender for Servers - prevented
disabling AV locally (`Set-MpPreference` was reverted). That is the endpoint
control working correctly, and it generated an MDE alert worth keeping as
evidence. Rather than weaken the endpoint, Phase 3 switched to native tradecraft:
AV does not block it (each action is individually legitimate), it is closer to
how real intrusions operate, and it generates the same SecurityEvent telemetry
the SIEM detections fire on. See docs/phase-3-attack/test.md gap 1.

## Still open

- ~~**How many VMs the lab has.**~~ SETTLED 2026-11-25 by the scope cut. The
  attacker VM is not built (item 16) and the tools VM belonged to Phase 7,
  which is cut (item 15). The lab is three VMs: DC01, SRV01, UBU01.
- **Defender for Identity on DC01.** The Blueprint lists it and says "sensor
  later" without naming a phase. Phase 2 is the natural home.
