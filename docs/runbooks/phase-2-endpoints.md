# Runbook: Phase 2 — Endpoints and identity

Follow in order. Prerequisite: Phase 0-1 done (tenant, trials, network, Bastion).

BEFORE YOU START: the subnets are private, so the VMs have no outbound path until
the NAT gateway exists. Agent enrollment, the Defender extension, Windows Update
and the Sysmon download all need egress — without it the VMs build but never
onboard, and Steps 3 to 6 fail with no obvious cause. Every apply in this phase
carries both flags:

    terraform apply -var="enable_victim_vms=true" -var="enable_nat_gateway=true"

The NAT gateway bills hourly, so drop the flag when the session ends.
This phase gives the SIEM something to watch: a small Active Directory and a Linux
server, their logs in Sentinel, onboarded to Defender for Endpoint, with identity
and cloud logs connected. The VM Terraform is in terraform/vms.tf.

## What this phase builds
- DC01: `Standard_D2as_v7` Windows (2 vCPU, 8 GB), domain controller.
- SRV01: `Standard_D2as_v7` Windows, domain member, the main victim.
- UBU01: `Standard_D2als_v7` Linux (2 vCPU, 4 GB), Linux victim (auditd).

The Blueprint specifies B2ms and B2s; neither is available to this subscription
in any region checked. See docs/deviations.md item 11. All three running is
about $10.70 a day, so deallocate between sessions - the budget alert lags
8-24 hours and will not catch a forgotten VM in time.
All in the victims subnet, no public IP, reached through Bastion.

## Step 0: Preflight, and one provider to register
Checked 2026-11-09, recorded in docs/phase-2-endpoints/evidence/phase2-01-preflight.txt.

Both VM sizes are available in eastus2 with no restrictions, and both images in
vms.tf resolve. That matters because Phase 1 lost an apply to a size this
subscription cannot use; this is the same check done before spending instead of
after failing. The Windows 2022 Azure Edition image is ScheduledForDeprecation
on 2027-02-01 - fine for this lab, but move to 2025 if it is ever rebuilt after
that date.

One blocker. `Microsoft.Insights` is NotRegistered, and the data collection
rules in Step 3 cannot be created without it. Registration is a SUBSCRIPTION
scope action, so the Terraform identity cannot do it - same situation as the
Phase 0-1 runbook's Step 5b. Sign in as the admin account and run:

    az login        # admin account, work or school
    az provider register --namespace Microsoft.Insights
    az provider register --namespace Microsoft.DevTestLab
    az provider register --namespace Microsoft.OperationsManagement
    az provider show -n Microsoft.Insights --query registrationState -o tsv
    az provider show -n Microsoft.DevTestLab --query registrationState -o tsv
    az provider show -n Microsoft.OperationsManagement --query registrationState -o tsv
    az login        # back to the Terraform account before any apply

Registration takes a couple of minutes and only needs doing once.

Two namespaces, and they are not the same thing despite the similar look -
`Microsoft.Insights` is Azure Monitor, which owns data collection rules, while
`Microsoft.SecurityInsights` (registered back in Phase 0) is Sentinel.
`Microsoft.DevTestLab` owns the auto-shutdown schedules in shutdown.tf, which
are ON by default; without it the Step 1 apply fails with "provider not
registered" after some of the VMs already exist.

Also confirm in the portal as admin, because the scoped identity cannot read it:
Defender for Cloud > Environment settings > the subscription > Defender for
Servers is on **Plan 2**. Plan 1 would still give Defender for Endpoint, but
Plan 2 is what carries the 500 MB/node/day free ingestion benefit this phase's
cost model depends on.

## Step 1: Build the three VMs
terraform/vms.tf already defines all three. They are gated behind
`enable_victim_vms` so Phase 1 did not build them. Turn them on:

    terraform plan  -var="enable_victim_vms=true" -var="enable_nat_gateway=true"
    # I read the plan, then:
    terraform apply -var="enable_victim_vms=true" -var="enable_nat_gateway=true"

Confirm all three have a private IP and no public IP. Deallocate them whenever
the session ends: `az vm deallocate` — shutting down inside the guest OS does not
stop billing.

## DNS, and why Step 2 has an extra apply in the middle
Found and fixed 2026-11-09. Step 2 joins SRV01 to soclab.local, and a domain
join is a DNS operation first: SRV01 has to resolve the domain's SRV records,
which only DC01 can answer once promoted. Every VM in the VNet uses
Azure-provided DNS by default, which has never heard of soclab.local, so the
join would have failed with "domain could not be contacted" - an error that
reads like a network fault immediately after a phase spent proving the network
blocks things.

Two changes in terraform/:

- DC01 has a STATIC private address, `var.dc01_private_ip` (10.30.20.10). It is
  the lab's DNS server once promoted, and the VNet setting has to name a fixed
  address. Changing it after DC01 exists recreates the VM, so it is decided now.
- `var.enable_domain_dns` points the VNet's DNS at that address. It defaults to
  OFF and must stay off during the build.

ORDER MATTERS, which is why this is a flag and not just always on. Point the
VNet at DC01 before DC01 is promoted and DC01 is asking itself for name
resolution while it is not yet a DNS server: no Windows Update, no agent
enrollment, and a failure that again looks like the network. The sequence is:

1. Build with Azure DNS (Step 1, flag off).
2. Promote DC01 (Step 2.1). dcpromo installs the DNS role and points DC01 at
   itself.
3. Flip the flag:

       terraform apply -var="enable_victim_vms=true"                        -var="enable_nat_gateway=true"                        -var="enable_domain_dns=true"

   Verified as an in-place VNet update, not a rebuild - nothing is destroyed.
4. Reboot SRV01 and UBU01. Azure VMs pick up a changed VNet DNS setting on
   their next DHCP lease renewal, not immediately (`ipconfig /renew` also does
   it).
5. Then join SRV01 (Step 2.2).

Keep `-var="enable_domain_dns=true"` on every later apply in this phase, or the
next one will quietly point the lab back at Azure DNS and break the domain.

## Step 2: Build a small Active Directory
Standalone machines give thin telemetry and the Phase 3 attacks do not work on
them, so build a real domain.
1. On DC01, install AD Domain Services and promote to a new forest, e.g. soclab.local.
2. Join SRV01 to the domain.
3. Create a few users and one or two groups. Give one service account a weak
   password ON PURPOSE and record it in build.md as a deliberate, documented
   weakness (attack surface for Kerberoasting in Phase 3).

## Step 3: Endpoint logging with Sysmon and the agent
1. Install Sysmon on DC01 and SRV01 with a vetted config (SwiftOnSecurity or Olaf
   Hartong), so noise is filtered at the source:
   `sysmon64.exe -accepteula -i sysmonconfig.xml`
2. In Sentinel, add the Windows Security Events connector and create a data
   collection rule (DCR) that installs Azure Monitor Agent on the two Windows VMs.
   Security events land in the `SecurityEvent` table.
3. Add a DCR (or extend the first) to collect Sysmon with the custom log path
   `Microsoft-Windows-Sysmon/Operational!*`. Sysmon lands in the `WindowsEvent`
   table, not `SecurityEvent`.
4. On UBU01, install AMA and collect Syslog or auditd.

COST GATE: the free 500 MB/node/day benefit covers the `SecurityEvent` table only,
and only for data arriving through the `Microsoft-SecurityEvent` stream in a custom
DCR. Building a DCR by itself does not trigger the benefit — check the stream name.
Sysmon in `WindowsEvent` never qualifies and bills at the per-GB rate, so keep the
Sysmon config tight (process create, network connect, image load). This is the
biggest ingestion dial.

## Step 4: Onboard to Defender for Endpoint
Because Defender for Servers Plan 2 is on the subscription (Phase 0), Defender for
Cloud auto-deploys the Defender for Endpoint extension (MDE.Windows / MDE.Linux).
No manual onboarding package.
1. Defender portal > Assets > Devices: confirm DC01, SRV01, UBU01 appear and show
   Onboarded (it can take a while after a VM first runs).
2. Record the onboarded status in build.md.

## Step 4b: Defender for Identity on DC01
The Blueprint lists Defender for Identity on DC01 but never assigns it a phase.
It belongs here, with the rest of identity. Install the sensor on DC01 from the
Defender portal (Settings > Identities > Sensors) once the domain from Step 2 is
up. Record it in build.md. If you defer it, say so in the close-out rather than
leaving it unexplained.

## Step 5: Identity and cloud logs into Sentinel
1. Entra admin center > Monitoring and health > Diagnostic settings > Add: send
   SignInLogs, NonInteractiveUserSignInLogs and AuditLogs to the Sentinel
   workspace. Sign-in logs land in `SigninLogs` and need Entra ID P1/P2 (you have
   it from the E5 trial).
2. Connect the Azure Activity data source in Sentinel (free to ingest).
3. Generate a couple of sign-ins (a normal one and a failed one on purpose).

## Step 6: Prove it in advanced hunting
Defender portal > Advanced hunting. Run one query per telemetry path.

Endpoint via Defender:
```kusto
DeviceProcessEvents
| where DeviceName startswith "SRV01"
| take 20
```

Raw Sysmon via the workspace (process create is Sysmon event ID 1):
```kusto
WindowsEvent
| where Provider == "Microsoft-Windows-Sysmon" and EventID == 1
| take 20
```

Identity:
```kusto
SigninLogs
| where TimeGenerated > ago(1d)
| project TimeGenerated, UserPrincipalName, ResultType, AppDisplayName
```

If all three return rows, the phase is done. Table names can differ between the
Defender portal and the Sentinel workspace views; if a query is empty, confirm the
table exists in the workspace before assuming the pipeline is broken.

## What to document (docs/phase-2-endpoints/)
- VMs: the Terraform and a screenshot of private IPs, no public IP.
- Domain: forest name, users/groups, the one deliberate weak service account.
- Sysmon + DCR: the config used, the DCR custom log path, which table each source
  lands in.
- MDE: a screenshot of the three devices Onboarded.
- Identity: the Entra diagnostic setting and the Azure Activity connector.
- Proof: the three advanced-hunting queries and their results, into test.md.

## Checkpoint
- [ ] Three VMs from Terraform, all private, reachable through Bastion
- [ ] A working domain with SRV01 joined
- [ ] Sysmon and AMA collecting, Sysmon config filtered
- [ ] All three devices Onboarded in Defender for Endpoint
- [ ] Entra sign-in/audit logs and Azure Activity flowing into Sentinel
- [ ] A Sysmon process event and an Entra sign-in both returned by hunting, saved to test.md

## Cost note
Compute runs during build/test (a few dollars). Standing cost after this phase is
storage for the three VMs (~$24/mo if kept) plus ingestion. Sysmon ingestion is
the dial to watch; SecurityEvent, identity and Azure Activity are largely free.
Deallocate between sessions; before a long pause, deallocate (or destroy) the VMs.

## Resuming after a deallocate (operational note, found 2026-11-28)
Confirmed twice: on Windows, the Azure Monitor Agent service does NOT survive a
deallocate -> start cycle. After `az vm start`, DC01 and SRV01 come up with the
AzureMonitorAgent service ABSENT (verified: Get-Service returns null at 15 min
uptime), so no SecurityEvent or Sysmon data flows. UBU01 (Linux) is unaffected
and reconnects on its own.

A single reboot fixes it - the extension handler re-runs on the warm boot and
reinstalls the service, which then reports within ~1 minute. So the resume
sequence for a session is:

    az vm start -g SOC-Lab -n DC01 -n SRV01 -n UBU01   # (or one at a time)
    # wait for them to boot, then reboot the two WINDOWS VMs once:
    az vm restart -g SOC-Lab -n DC01
    az vm restart -g SOC-Lab -n SRV01
    # confirm: Heartbeat for all three in the last few minutes

Do this before running anything that needs Windows telemetry (all of Phase 3's
detection). It costs ~5 minutes and is the difference between the Kerberoast
being captured and silently missed.

## Common pitfalls
- Collecting all of Sysmon -> gigabytes a day at the per-GB rate. Filter it.
- Expecting Sysmon in SecurityEvent -> it is in WindowsEvent, and not in the free benefit.
- Standalone machines -> the Phase 3 AD attacks will not work. Build the domain.
- Sign-in logs empty -> confirm the Entra diagnostic setting and your P1/P2 from E5.
