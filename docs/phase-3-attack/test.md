# Phase 3: Attack and detect - test record

Every row is a technique that was actually run, with the query that found it
and the evidence file behind it. A technique that was NOT detected is a row
too - that is a coverage gap, and recording it is worth more than a clean sheet.

## Tests
| Test / technique | ATT&CK ID | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- | --- |
| PowerShell execution | T1059.001 | process create in Sysmon / DeviceProcessEvents | | | |
| Kerberoasting the weak service account | T1558.003 | TGS request visible in identity or security events | | | |
| Credential dumping attempt | T1003 | Defender for Endpoint alert | | | |
| A technique deliberately not covered | | NOT detected | | | |

## Checkpoint
- [ ] At least four techniques run, each with its ATT&CK ID
- [ ] Each detected technique has the query that found it saved to evidence
- [ ] At least one honest coverage gap recorded
- [ ] Atomic cleanup run; VMs deallocated
