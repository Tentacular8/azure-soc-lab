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

## Still open

- **How many VMs the lab has.** The Blueprint says "only four VMs bill by the
  hour" in one place and "5 VMs at 40 hours (two Windows, three Linux)" plus
  "three VMs kept, two rebuilt per session" in its cost model. The attacker VM
  (`attack` subnet, Kali + Atomic runner) and the tools VM (`soc` subnet,
  Splunk + Velociraptor + AI runner) have no Terraform and no phase assigned.
  Working assumption: attacker VM in Phase 3, tools VM in Phase 7.
- **Defender for Identity on DC01.** The Blueprint lists it and says "sensor
  later" without naming a phase. Phase 2 is the natural home.
