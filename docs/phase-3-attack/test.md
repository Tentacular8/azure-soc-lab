# Phase 3: Attack and detect - test record

Every row is a technique that was actually run, with the query that found it
and the evidence behind it. A technique that was NOT detected is a row too -
that is a coverage gap, and recording it is worth more than a clean sheet.

All attacks were run from SRV01 (10.30.20.11) as `labadmin@soclab.local` over
Bastion. Detection is the SIEM layer: Security events shipped by the Azure
Monitor Agent DCR into the `Sentinel-Logging` workspace (`SecurityEvent` table).
Run date: 2026-11-28.

## Tests
| Test / technique | ATT&CK ID | Expected | Actual | Pass? |
| --- | --- | --- | --- | --- |
| Create a rogue local admin (native `net.exe`) | T1136.001 | 4720 + 4732 in SecurityEvent | 4720 (backdooradm) + 4732 (Administrators) + 4688 (net.exe/net1.exe), attributable to labadmin on SRV01 | YES |
| Kerberoast the weak service account | T1558.003 | 4769 TGS request for the svc_sql SPN | 4769 on DC01 for `svc_sql` (MSSQLSvc/srv01.soclab.local:1433), requestor labadmin, from SRV01, success | YES |
| PowerShell execution | T1059.001 | process-create event | 4688 for powershell.exe seen organically, but **no command line** (see gap 2) | PARTIAL |
| Install an offensive framework (Atomic Red Team) | - | n/a | BLOCKED by Defender for Endpoint / AMSI (see gap 1) | n/a - control worked |

## What was detected, and how

### T1136.001 - Create Account (PASS)
Run on SRV01:
```
net user backdooradm <password> /add
net localgroup Administrators backdooradm /add
```
Found in the workspace (parsed, abbreviated):
```
22:48:37  4688  net.exe -> net1.exe   Subject=labadmin
22:48:37  4720  user created          Subject=labadmin  Target=backdooradm
22:48:37  4732  added to Users
22:48:47  4688  net.exe -> net1.exe   Subject=labadmin
22:48:47  4732  added to Administrators  Subject=labadmin
```
Detection query:
```kql
SecurityEvent
| where EventID in (4720, 4732)
| where Computer has "SRV01"
| project TimeGenerated, EventID, Activity, SubjectUserName, TargetUserName
| order by TimeGenerated desc
```

### T1558.003 - Kerberoasting (PASS, with a finding)
Run on SRV01 (native, no offensive tooling - a legitimate Kerberos TGS request,
so AV does not fire):
```
Add-Type -AssemblyName System.IdentityModel
([adsisearcher]"(&(objectCategory=user)(servicePrincipalName=*))").FindAll() | ForEach-Object {
  New-Object System.IdentityModel.Tokens.KerberosRequestorSecurityToken -ArgumentList $_.Properties.serviceprincipalname[0]
}
```
Found on DC01 (the KDC logs 4769), 22:55:14, one requestor pulling three SPNs in
the same second:
```
Svc=svc_sql  Req=labadmin@SOCLAB.LOCAL  Enc=AES256  Opts=0x40810000  Status=0x0  IP=10.30.20.11
Svc=krbtgt   Req=labadmin@SOCLAB.LOCAL  Enc=AES256  Opts=0x40810000  Status=0x0  IP=10.30.20.11
Svc=DC01$    Req=labadmin@SOCLAB.LOCAL  Enc=AES256  Opts=0x40810000  Status=0x0  IP=10.30.20.11
```

**Finding 1 - the fields are not in dedicated columns.** In this workspace the
4769 `ServiceName`, `TargetUserName`, `TicketEncryptionType` and `TicketOptions`
values are NOT materialized columns (they came back empty); they live in the raw
`EventData` XML. The detection has to `extract()` them, e.g.
`extract('TicketEncryptionType">([^<]+)', 1, EventData)`. A rule written against
the column names alone silently returns nothing.

**Finding 2 - the encryption is AES256, not RC4.** The roast returned AES256
(0x12) tickets, because Server 2022 and the account support AES by default. The
textbook Kerberoast detection keys on `TicketEncryptionType == 0x17` (RC4) and
would have MISSED this real attack. The robust signal is behavioural, not
encryption-based: one requestor pulling tickets for several **user-account**
SPNs (not computer `$` accounts) in a short window, with roast ticket options
`0x40810000`. That is what the Phase 4 analytics rule fires on.

Behavioural detection query (the Phase 4 rule logic):
```kql
SecurityEvent
| where EventID == 4769
| extend Svc  = extract('ServiceName">([^<]+)', 1, EventData)
| extend Req  = extract('TargetUserName">([^<]+)', 1, EventData)
| extend Opts = extract('TicketOptions">([^<]+)', 1, EventData)
| where Svc !endswith "$" and Svc != "krbtgt"   // user-account SPNs only
| where Opts == "0x40810000"                      // roast-style options
| summarize SPNs = make_set(Svc), Requests = count() by Req, bin(TimeGenerated, 5m)
| where array_length(SPNs) >= 1                   // tune: >=2 for burst-only
```

## Coverage gaps (honest record)

1. **Atomic Red Team could not be installed.** Defender for Endpoint (AMSI)
   blocked the installer as malicious, and Tamper Protection (on by default with
   Defender for Servers) prevented disabling AV locally. This is the endpoint
   control working correctly, and it generated an MDE alert in the Defender
   portal - defence-in-depth evidence. We pivoted to native tradecraft, which is
   both unblockable and more realistic. See docs/deviations.md item 21.

2. **No process command lines.** The 4688 events carry process *names* but an
   empty `CommandLine`, because "Include command line in process creation events"
   is not enabled. Detections that need arguments (encoded PowerShell, LOLBin
   flags) are blind until either that audit policy is turned on or Sysmon
   Event ID 1 is used. Recorded as a tuning item, not fixed, to keep the gap
   visible.

3. **RC4-only Kerberoast detection would miss this.** See Finding 2 above. Left
   as a deliberate teaching gap: the naive rule is written AND shown to fail, and
   the behavioural rule replaces it.

## Checkpoint
- [x] Techniques run with ATT&CK IDs (T1136.001, T1558.003; T1059.001 partial)
- [x] Each detected technique has the query that found it
- [x] Honest coverage gaps recorded (three)
- [ ] VMs deallocated at end of session
