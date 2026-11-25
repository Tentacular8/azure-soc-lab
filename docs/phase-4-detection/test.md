# Phase 4: Detection engineering - test record

## Tests
| Test / technique | ATT&CK ID | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- | --- |
| `sigma convert` on every rule | n/a | all convert, no errors | | | |
| CI fails on a deliberately broken rule | n/a | the build goes red | | | |
| Rule deployed by Terraform appears in Sentinel | n/a | visible in Analytics | | | |
| A rule fires on Phase 3 attack data | | incident raised | | | |

## Checkpoint
- [ ] Sigma rules committed, converting cleanly
- [ ] CI runs the conversion and can fail
- [ ] Rules deployed by Terraform, not by hand in the portal
- [ ] At least one rule demonstrably fires on real Phase 3 telemetry
