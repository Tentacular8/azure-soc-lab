# Phase 2: Endpoints and identity

## Plan (write before building)
- Objective: give the SIEM something to watch. Build a small AD plus a Linux
  server, wire their logs into Sentinel, onboard them to Defender for Endpoint,
  and connect identity and cloud logs.
- Resources to create: DC01 and SRV01 (Windows Server, B2ms), UBU01 (Ubuntu,
  B2s), all in the victims subnet; a domain (e.g. soclab.local) with a few users
  and one deliberately weak service account; Sysmon + AMA + data collection
  rules; Entra ID diagnostic settings; the Azure Activity connector.
- Design decision and why: a real domain, not standalone machines, because the
  Phase 3 AD attacks need it. Filter Sysmon hard: it lands in WindowsEvent and
  is NOT covered by the free 500 MB/day benefit (SecurityEvent only).
- Expected cost and lab hours: a few dollars of compute across the build;
  standing cost is storage (~$24/mo if VMs kept) plus Sysmon ingestion.
- Teardown method: deallocate between sessions; destroy before a long pause.

## Records
- `build.md` - what was actually built, what broke, what it cost (filled while building)
- `test.md` - the tests, their evidence and the phase checkpoint (filled after)
- `evidence/` - screenshots and output files, named per `docs/evidence-conventions.md`

## Close out
- Learned:
- Open items:
- Torn down:
