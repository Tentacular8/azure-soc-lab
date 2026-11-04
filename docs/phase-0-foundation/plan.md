# Phase 0: Tenant and trials

## Plan (write before building)
- Objective: stand up the Azure tenant and all trials in one week so the 30-day
  clocks overlap, and put the cost guardrails in place before anything is built.
- Resources to create: Azure free account + pay-as-you-go upgrade; Microsoft 365
  E5 trial (25 licenses, Entra ID P2, Defender suite); Sentinel workspace;
  Defender for Cloud + Defender for Servers Plan 2 trial; a budget alert; a Log
  Analytics daily cap.
- Design decision and why: start all trials together so month one is near free;
  learn Sentinel in the Defender portal because the Azure portal experience for
  Sentinel is no longer supported after 2027-03-31.
- Expected cost and lab hours: ~$0 (covered by the $200 credit and trials).
- Teardown method: trials lapse on their own; nothing billable left running.

## Records
- `build.md` - what was actually built, what broke, what it cost (filled while building)
- `test.md` - the tests, their evidence and the phase checkpoint (filled after)
- `evidence/` - screenshots and output files, named per `docs/evidence-conventions.md`

## Close out
- Learned:
  - Azure NSGs are not deny-by-default inside a VNet, which is the single most
    important thing this phase surfaced. It changed the Terraform, not just a
    document.
  - Least privilege has consequences you have to design around rather than
    work around. The scoped Terraform identity cannot read Cost Management and
    cannot register resource providers; both are correct, and both needed an
    explicit answer instead of a wider role.
  - Portal UI is not a reliable source of truth. A half-loaded Defender portal
    showed a Microsoft Sentinel nav entry that did not exist, and a collapsed
    sign-in window hid the work/school option entirely. Verify from the API.
  - The runbook's own order did not work: the workspace and the budget both
    need the resource group that the runbook created two steps later.
- Open items:
  - Three resource providers still need registering by the admin account
    (Microsoft.Network, Microsoft.Compute, Microsoft.SecurityInsights).
  - The Terraform identity's write permission is untested until the first apply.
  - Trial start dates still need capturing as screenshots; the four clocks are
    the one thing no CLI read can reconstruct later.
- Torn down: n/a (no billable resources)
