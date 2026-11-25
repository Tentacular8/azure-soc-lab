# Phase 4: Detection engineering - build record

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |
| `detections/*.yml` | hand-written Sigma | source of truth for every rule | |
| KQL conversion | `sigma convert -t kusto` | run in CI and locally | |
| Sentinel analytics rules | `terraform apply` | `azurerm_sentinel_alert_rule_scheduled` | |
| CI workflow | GitHub Actions | converts every rule on push; fails the build if one breaks | |

## What went wrong
| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |

## Actual cost
| Date | What | Cost |
| --- | --- | --- |
