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

## The constraint

The trial clocks, not effort, set the deadline. The Sentinel workspace was
created 2026-11-04, so the 30-day clocks most likely expire 2026-12-04/05 - but
the trial start dates were never captured (an open item since Phase 0), so
**confirm the real dates in the portal before relying on this**.

## Sequencing rule: trial-dependent work first

Some of what is left needs a live trial. Most of it does not, because workspace
retention is 30 days and data collected this week outlives the trials.

| Needs the trials alive | Survives their expiry |
| --- | --- |
| Defender for Endpoint onboarding (Defender for Servers) | Phase 4 detection engineering |
| Entra sign-in logs (P1/P2 from the E5 trial) | Sigma to KQL conversion |
| Sentinel ingestion of endpoint and identity data | README, ATT&CK map, video, publishing |

So: collect the data early, analyse it late. If a clock runs out mid-week the
back half of the plan still works.

## The days

| Day | Work | Done when |
| --- | --- | --- |
| 1 | Confirm trial dates. Apply Phase 2 infra. Promote DC01, flip `enable_domain_dns`, reboot members, join SRV01. | A domain exists and SRV01 is in it |
| 2 | Sysmon + AMA/DCR, MDE onboarding confirmed, Entra diagnostics, Azure Activity. Three hunting queries. | Phase 2 checkpoint ticked |
| 3 | Phase 3: Atomic Red Team, Kerberoasting, triage in Defender. | Techniques run and found, with ATT&CK IDs |
| 4 | Phase 4: Sigma to KQL, analytics rules deployed, CI check. | A rule fires on the Phase 3 data |
| 5 | Wrap-up: README, ATT&CK coverage map, demo video. | Repo reads as finished |
| 6 | Teardown, cancel, make public. | `docs/wrap-up/teardown-and-cancel.md` fully ticked |

Day 1 is the longest. Budget 3-4 hours: agent enrollment and MDE onboarding
take real time after first boot, and building then deallocating twenty minutes
later leaves no telemetry and no obvious reason why.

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
