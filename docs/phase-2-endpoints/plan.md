# Phase 2: Endpoints and identity

## Plan (write before building)
- Objective: give the SIEM something to watch. Build a small AD plus a Linux
  server, wire their logs into Sentinel, onboard them to Defender for Endpoint,
  and connect identity and cloud logs.
- Resources to create: DC01 and SRV01 (Windows Server, `Standard_D2as_v7`),
  UBU01 (Ubuntu, `Standard_D2als_v7`), all in the victims subnet; a domain (e.g. soclab.local) with a few users
  and one deliberately weak service account; Sysmon + AMA + data collection
  rules; Entra ID diagnostic settings; the Azure Activity connector.
- Design decision and why: a real domain, not standalone machines, because the
  Phase 3 AD attacks need it. Filter Sysmon hard: it lands in WindowsEvent and
  is NOT covered by the free 500 MB/day benefit (SecurityEvent only).
- Expected cost and lab hours: at 40 lab hours, about $18 of compute (two
  Windows D2as_v7 at $0.1830/hr, one Linux D2als_v7 at $0.0804/hr) plus ~$24/mo
  storage if the VMs are kept, plus Sysmon ingestion. The B-series the Blueprint
  specified is unavailable to this subscription - see docs/deviations.md item 11.
  Left running continuously these three cost about $10.70 a day, so deallocate
  between sessions: the budget alert lags 8-24 hours and cannot catch it in time.
- Teardown method: deallocate between sessions (`az vm deallocate`); re-apply
  without `enable_victim_vms` before a long pause. Always drop
  `enable_nat_gateway` when the session ends - it bills hourly even when idle.
- How it is built: the VMs are gated off by default so Phase 1 stayed at ~$0.
  This phase needs both flags on every apply:
  `terraform apply -var="enable_victim_vms=true" -var="enable_nat_gateway=true"`

## Records
- `build.md` - what was actually built, what broke, what it cost (filled while building)
- `test.md` - the tests, their evidence and the phase checkpoint (filled after)
- `evidence/` - screenshots and output files, named per `docs/evidence-conventions.md`

## Close out
- Learned:
  - "Succeeded" agents with zero telemetry: the VMs had no managed identity, so
    the Azure Monitor Agent could not authenticate and never reported. Adding a
    system-assigned identity fixed it - heartbeats appeared within a minute.
  - `SecurityEvent` would not provision because Sentinel was never actually
    onboarded in Phase 0 (the portal implied it was). Caught here and fixed as
    code - deviations item 19.
  - A domain join is a DNS operation first. Members cannot join until the VNet's
    DNS points at the promoted DC, so DNS is gated behind its own flag to avoid a
    chicken-and-egg at build time - deviations item 13.
  - The Windows AMA service does not survive a deallocate -> start cycle; it needs
    a warm reboot on resume.
- Open items:
  - The Entra `SigninLogs` and Azure Activity connectors were not completed - they
    need tenant/subscription rights beyond the scoped Terraform identity, and fell
    outside scope after the Phase 5-7 cut.
- Torn down: yes - 2026-11-30. DC01, SRV01, UBU01, their disks and NICs, the
  AMA/MDE extensions and the data collection rules were removed by
  `terraform destroy`; the subscription was then cancelled.
