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
- Open items:
- Torn down: n/a (no billable resources)
