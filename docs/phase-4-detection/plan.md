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

## Close out (written 2026-11-28)
- Learned:
  - Detections-as-code works, but the generic Sigma->KQL path is not magic. Two
    real limits showed up: the pinned Sigma toolchain cannot parse `not`
    (negation) in a condition, and this workspace stores 4769/4732 detail fields
    in the raw `EventData` XML rather than as columns - so the converted KQL
    returned nothing until it was rewritten to `extract()` the fields. The
    deployed rules are therefore source-of-truth Sigma + hand-finalized KQL.
  - Encryption-type-based Kerberoast detection (RC4 / 0x17) is a trap. The lab
    roast came back AES256; a behavioural rule (user-account SPN + roast ticket
    options) catches it, an RC4 rule does not.
  - Both rules were validated by running their exact KQL against the real Phase 3
    data: one true-positive each, with krbtgt/DC01$ correctly excluded.
- Open items:
  - CI gate is structural (PyYAML), not full `sigma check`, until the Kusto
    backend supports pySigma 2.x (which fixes the negation bug). Revisit when
    AttackIQ ships a 2.0-compatible backend.
  - 4688 process events carry no command line (audit policy / Sysmon) - a
    tuning item from Phase 3, not addressed here.
  - Rules run hourly; an on-demand "fire now" was proven via the query, not via a
    generated incident (that waits for the schedule).
- Torn down: yes - 2026-11-30. The two analytics rules and the Sentinel
  onboarding went with `terraform destroy`; the workspace was deleted and the
  subscription cancelled.
