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

## Build record
| Resource | How created | Key config (no secrets) | Screenshot |
| --- | --- | --- | --- |

## Test record
| Test / technique | ATT&CK ID | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- | --- |
| Sysmon process event in advanced hunting | - | rows returned | | | |
| Entra sign-in in SigninLogs | - | rows returned | | | |

## Close out
- Learned:
- Open items:
- Torn down:
