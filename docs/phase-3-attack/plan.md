# Phase 3: Attack and detect

## Plan (write BEFORE building anything in the tenant)
- Objective: run known techniques against the lab and triage what Defender and
  Sentinel actually saw. The point is not that the attacks succeed - it is that
  the telemetry built in Phase 2 catches them, and that the gaps are recorded
  honestly where it does not.
- Resources to create: none in Azure. Every technique runs inside VMs that
  already exist.
- Design decision and why: **no Kali attacker VM.** The Blueprint puts one in
  the `attack` subnet, but it was never given Terraform or a phase (an open item
  in `docs/deviations.md`). Building one now costs an hour and about $0.09/hour
  to produce telemetry that is identical to running the same techniques from
  SRV01 as a domain user. Atomic Red Team runs locally on SRV01; Kerberoasting
  runs from SRV01 against the deliberately weak service account created in Phase
  2 Step 2. The `attack` subnet and its NSG rules stay built and proven from
  Phase 1 - they are simply not populated in this pass. Recorded, not hidden.
- Expected cost and lab hours: no new resources. One session, 2-3 hours of VM
  time. Ingestion rises while the atomics run, which is what the Sysmon filter
  and the 1 GB/day cap are there for.
- Teardown method: `az vm deallocate` at the end of the session. Atomic Red Team
  writes files and registry keys - run `Invoke-AtomicTest <T#> -Cleanup` after
  each technique so the next run starts clean.

## Techniques (fill in as they run; ATT&CK IDs go in test.md)
Pick a handful that the Phase 2 telemetry should plausibly catch, rather than a
long list that mostly lands in tables nobody collected:

- T1059.001 PowerShell - process creation, Sysmon event 1
- T1003 credential dumping attempt - should hit Defender for Endpoint
- T1558.003 Kerberoasting - the weak service account, against DC01
- T1136 create account - identity telemetry
- One technique expected NOT to be caught, recorded as a gap

## Close out (write at the end of the phase)
- Learned:
- Open items:
- Torn down:
