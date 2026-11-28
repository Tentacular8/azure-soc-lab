# Detections

Sigma rules and their converted output live here (Phase 4).

Layout:
- `sigma/`       the source Sigma rules (write once)
- `kql/`         KQL for each rule (sigma-cli where it converts; hand-finalized
                 where the workspace schema or the toolchain's negation bug
                 requires it - see docs/phase-4-detection/build.md)
- `spl/`         SPL for Splunk (not used in the current scope)
- `pipelines/`   sigma-cli pipeline that pins the SecurityEvent table
- `requirements.txt`  pinned Sigma toolchain
- `validate_sigma.py` structural CI gate

Rules are deployed as Sentinel analytics rules by **Terraform**
(`terraform/analytics.tf`), NOT Sentinel Repositories - connecting a repo needs
Owner on the subscription and the lab identity is Contributor on one resource
group (docs/deviations.md item 17).

Each rule maps to an ATT&CK technique and was proven to fire on real Phase 3
telemetry; evidence is in `docs/phase-3-attack/test.md` and
`docs/phase-4-detection/build.md`.
