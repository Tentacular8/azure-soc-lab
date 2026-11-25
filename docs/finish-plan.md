# Finish plan - the last week

Written 2026-11-25, after a three-week pause. The project resumes with a hard
deadline: the trials that make this lab free are about to expire, and the point
of the exercise is a finished portfolio piece, not a perfect one.

## Scope decision: Phases 2, 3, 4, then wrap up

Phases 5, 6 and 7 are **cut**. Recorded here rather than quietly dropped,
because an honest scope decision is itself worth showing.

| Phase | Decision | Why |
| --- | --- | --- |
| 5 - Automate and respond | Cut (stretch goal) | Logic Apps playbook, Jira ticket, AI triage comment. Roughly half a day if Phase 4 lands early. Taken only if it is free. |
| 6 - Network and OT | Cut | VNet TAP preview plus CISA Malcolm plus GRFICS. Days of work, and the preview feature is a dependency nobody controls. |
| 7 - Second cloud, second SIEM | Cut | A whole AWS footprint and a Splunk deployment with BOTS v3. A separate project wearing this project's name. |

Phases 0-4 plus a wrap-up is a complete arc: infrastructure as code, endpoints
and identity, attack, detection engineering, documented and published. A
half-built Phase 6 would subtract from that, not add to it.

## The constraint: four clocks, not two

Dates from the account holder 2026-11-25. The two marked "stated" are what the
portal and the welcome mail imply; the two marked "derived" were never captured
as evidence, which has been an open item since Phase 0.

| Clock | Ends | How known | What happens after |
| --- | --- | --- | --- |
| **$200 Azure credit** | **2026-11-30** | stated | Nothing stops. The subscription was upgraded to pay-as-you-go in Phase 0, so usage simply starts charging the card. |
| Microsoft 365 E5 trial | 2026-12-03 | stated | Entra ID P1/P2 lapses, so `SigninLogs` stop. Cancel it or it can roll into a paid subscription. |
| Defender for Servers Plan 2 | ~2026-12-04, derived | derived from the workspace creation date | Bills **$0.02 per VM-hour**, per VM, for as long as the plan is on - whether or not anyone is using it. |
| Microsoft Sentinel free trial | ~2026-12-05, derived | derived (31 days from workspace creation, 2026-11-04) | Ingestion bills per GB. Harmless with no VMs running, since nothing is sending data. |

The welcome mail quoted by the account holder names no expiry date at all - it
says "12 months of free services and a USD200 credit", which are two different
benefits on two different clocks. The 12 months of free services survives well
past the credit, but it is close to useless to this lab: its free VM allowance
is B-series, and the B-series is not available to this subscription in any
region checked (deviation 11).

**The binding date is 2026-11-30**, and the thing that makes it binding is
pay-as-you-go. There is no wall, no shutdown, no warning mail - the meter just
starts counting against a real card.

## What this changes: split the work by what it needs

Compute is the only expensive thing here. So the plan splits on 11-30:

**Before 2026-11-30 - needs VMs running and trials alive**
- Phase 2 in full (build, domain, Sysmon/AMA, MDE onboarding, identity logs)
- Phase 3 in full (attacks, triage)
- Phase 4 ideally, since it is free while the credit lasts

**On 2026-11-30 - the hard stop**
- `terraform destroy` the VMs and NAT gateway
- **Defender for Cloud: set every plan to Off.** This one is easy to forget and
  it is the only thing here that bills per hour for VMs that no longer exist in
  anyone's mind but Azure's.

**After 2026-11-30 - costs approximately nothing, so it has no deadline**
- Phase 4 if it slipped: analytics rules query data already in the workspace
- The entire wrap-up: README, ATT&CK coverage map, demo video, publishing
- Cancel the E5 trial by 2026-12-03

That split is what makes five days workable. Only the first block is under
real time pressure; the half of the project a reviewer actually looks at is
not.

## The days (recut 2026-11-25: Thu and Fri are gone)

Thanksgiving and travel take out 11-26 and 11-27, which were Phase 2 telemetry
and Phase 3. That collapses the middle of the week, so the rule hardens: get
every compute- and trial-dependent thing done on the days the VMs are actually
running (today and the weekend), and push everything that only needs stored
data past the teardown.

| Day | Date | Work | Status |
| --- | --- | --- | --- |
| 1 | Wed 11-25 | Phase 2 infra + domain. **Then push into telemetry:** Sysmon, AMA/DCR, Entra diagnostics, Azure Activity. Data flowing before the long break. | infra + domain done; telemetry in progress |
| - | Thu 11-26 | Thanksgiving - off | - |
| - | Fri 11-27 | Travel - off | - |
| 2 | Sat 11-28 | Phase 3: Atomic Red Team, Kerberoast svc_sql, triage. Start Phase 4 if there is time. | - |
| 3 | Sun 11-29 | Phase 4: Sigma to KQL, rules deployed, one fires on Phase 3 data. | - |
| 4 | Mon 11-30 | **HARD STOP. Destroy the VMs, turn off every Defender plan, capture final cost.** | - |
| after | 12-01+ | Wrap-up at zero cost: README, ATT&CK map, demo video, publish. Cancel E5 by 12-03. | - |

Why today matters more now: the two off days sit right where the telemetry
pipeline was supposed to settle. If the pipeline is flowing before the break,
the data keeps arriving while the VMs run, and Saturday opens straight onto the
attacks instead of onto plumbing. If today also reaches one attack end to end,
the weekend has slack it would not otherwise have.

The teardown on 11-30 cannot move - it is the credit expiry, not a preference.
Everything after it (the entire wrap-up, which is the half a reviewer reads)
runs against the workspace's 30-day stored data and needs no VM and no trial.
So a slip costs polish, never the project.

## Cost

Three VMs are $0.4464/hour with auto-shutdown at 23:00 Eastern already in the
Terraform (`shutdown.tf`). NAT gateway, disks and ingestion add to that.
At realistic session hours the week should land in the tens of dollars, not
hundreds. Deallocate at the end of every session and drop
`-var="enable_nat_gateway=true"` when the session ends.

## Non-negotiable

Teardown. The subscription outlives the credit, and a resource forgotten after
the credit lapses is a real charge on a real card. The checklist in
`docs/wrap-up/teardown-and-cancel.md` is part of the project, not an afterthought.
