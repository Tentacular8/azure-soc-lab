# Phase 4: Detection engineering

## Plan (write BEFORE building anything in the tenant)
- Objective: stop writing detections by hand in a portal and start treating them
  as code. Sigma rules in the repo, converted to KQL, deployed as Sentinel
  analytics rules, with a CI check that the conversion still works. Then prove a
  rule fires on the Phase 3 attack data.
- Resources to create: Sentinel scheduled analytics rules
  (`azurerm_sentinel_alert_rule_scheduled`), a `detections/` directory of Sigma
  YAML, and a GitHub Actions workflow that converts and validates them.
- Design decision and why: **Terraform, not Sentinel Repositories.** The
  Blueprint names Sentinel Repositories, which connects Sentinel to a GitHub
  repo and syncs content. Two reasons to go the other way here. First,
  connecting a repository needs Owner on the subscription; the Terraform
  identity is Contributor on one resource group, and widening it to satisfy a
  convenience feature would undo the least-privilege design that Phase 0 spent
  real effort on. Second, this lab is already entirely Terraform-driven - adding
  a second, portal-based deployment path for one artefact type would make the
  repo less coherent, not more capable. Sigma stays the source of truth;
  `sigma-cli` converts; Terraform deploys. Recorded in `docs/deviations.md`.
- Expected cost and lab hours: ~$0. Analytics rules do not bill; the queries run
  against data already ingested. One session, 3-4 hours, and the VMs do not even
  need to be running - this phase works entirely against stored data.
- Teardown method: the rules are Terraform, so they go with `terraform destroy`.
  Nothing persists outside the workspace.

## Rules to write
Start from the techniques that Phase 3 actually produced telemetry for. A rule
that fires on data this lab really generated is worth more than ten rules
copied from a public repo that fire on nothing.

## Close out (write at the end of the phase)
- Learned:
- Open items:
- Torn down:
