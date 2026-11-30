# ATT&CK coverage map

What was run against the lab in Phase 3 and what the detections caught —
including what they did not. A map with honest gaps reads as competence; a map
claiming full coverage reads as a copy.

All techniques were executed on **SRV01** (a domain member) as a domain user,
over Bastion, using **native tooling** — no third-party offensive framework (one
was tried and blocked; see below). Detection is the **SIEM layer**: Windows
Security events shipped by the Azure Monitor Agent into Microsoft Sentinel, with
two standing scheduled analytics rules in `terraform/analytics.tf`. Microsoft
Defender for Endpoint provides a second, endpoint layer on the same hosts.

## Coverage

| Technique | ATT&CK ID | Tactic | How it was run | Detection | Status |
| --- | --- | --- | --- | --- | --- |
| Create Account | T1136.001 | Persistence | `net.exe` creates a rogue local admin | Sentinel rule on **4732** (added to Administrators); also 4720 + 4688 | ✅ Detected (SIEM rule) |
| Kerberoasting | T1558.003 | Credential Access | native PowerShell TGS request for the `svc_sql` SPN | Sentinel rule on **4769** (user-account SPN, roast options) | ✅ Detected (SIEM rule) |
| PowerShell | T1059.001 | Execution | PowerShell process execution | **4688** process creation (name only) | ⚠️ Partial — see gap 2 |
| Install offensive framework (Atomic Red Team) | — | — | installer blocked by Defender for Endpoint / AMSI | **MDE alert** in the Defender portal | ✅ Detected (endpoint layer); install prevented |

## The two standing analytics rules
- **Kerberoasting — TGS for a user-account SPN** (severity High, T1558). Fires on
  4769 where the service is a *user* account (not a computer `$` account),
  excluding `krbtgt`, with roast-style ticket options `0x40810000`. Source:
  `detections/sigma/kerberoasting_4769.yml` → `detections/kql/kerberoasting_4769.kql`.
- **Member added to local Administrators** (severity Medium, T1136). Fires on 4732
  where the target group is Administrators. Source:
  `detections/sigma/local_admin_added_4732.yml` → `detections/kql/local_admin_added_4732.kql`.

Both were validated by running their exact KQL against the live attack data: one
true positive each, with the noise (`krbtgt`, the computer account) correctly
excluded. Evidence in [phase-3-attack/test.md](phase-3-attack/test.md).

## Honest gaps
1. **An RC4-only Kerberoast rule would miss this attack.** The roast returned
   **AES256** (`0x12`), not RC4 (`0x17`). The common copy-paste detection keys on
   RC4 and would have returned nothing here. The deployed rule keys on the
   *behaviour* — a user-account SPN ticket with roast options — not the encryption
   type.
2. **No process command lines.** 4688 events carry process *names* but no
   arguments, because command-line process auditing is off. Detections that need
   arguments (encoded PowerShell, LOLBin flags) are blind until that audit policy,
   or Sysmon Event ID 1, is enabled. Recorded, not fixed.
3. **Detail fields live in `EventData`, not columns.** In this workspace the
   4769 / 4732 detail fields (ServiceName, TicketOptions, TicketEncryptionType,
   MemberName, …) are only in the raw `EventData` XML, so a rule written against
   the column names silently returns nothing. The rules `extract()` them.
4. **Breadth is deliberately small.** Two standing rules, on the techniques this
   lab actually generated telemetry for — not a wall of rules copied from a public
   repo that fire on nothing collected here. The cut Phases 5–7 would have added
   response automation and more data sources.

## Layers, to be precise
- **SIEM (validated):** the two Sentinel analytics rules above — deployed as code,
  proven against real data.
- **Endpoint (present):** Defender for Endpoint blocked the Atomic Red Team
  installer and raised an alert — defence-in-depth, visible in the Defender portal
  rather than the Sentinel workspace. The MDE → Sentinel connector was out of
  scope after the Phase 5–7 cut, so endpoint alerts are not queryable alongside
  the SIEM rules here.

## Mapping summary
- **Tactics touched:** Persistence (T1136.001), Credential Access (T1558.003),
  Execution (T1059.001).
- **Detected by a deployed SIEM rule:** T1136.001, T1558.003.
- **Partial (telemetry present, enrichment missing):** T1059.001.
- **Caught by the endpoint layer, not the SIEM:** the offensive-framework install.
