#!/usr/bin/env python3
"""Structural validation for the Sigma rules in detections/sigma/.

This is the CI hard gate. It deliberately does NOT use pySigma to parse the
rule conditions: the pinned toolchain (see requirements.txt) has a bug that
raises "'str' object is not callable" on any condition containing `not`, which
would crash both `sigma check` and `sigma convert`. So we validate structure
with PyYAML only - well-formed YAML, the required Sigma keys, a detection block
with at least one selection and a condition. Full conversion is run separately
as a non-blocking smoke test in the workflow.
"""
import glob
import sys

import yaml

REQUIRED_TOP = ["title", "id", "logsource", "detection"]
errors = []
rules = sorted(glob.glob("detections/sigma/*.yml"))

for path in rules:
    try:
        with open(path, encoding="utf-8") as fh:
            doc = yaml.safe_load(fh)
    except (yaml.YAMLError, OSError) as exc:
        errors.append(f"{path}: cannot parse YAML: {exc}")
        continue

    if not isinstance(doc, dict):
        errors.append(f"{path}: top level is not a mapping")
        continue

    for key in REQUIRED_TOP:
        if key not in doc:
            errors.append(f"{path}: missing required key '{key}'")

    detection = doc.get("detection", {})
    if not isinstance(detection, dict):
        errors.append(f"{path}: 'detection' is not a mapping")
        continue
    if "condition" not in detection:
        errors.append(f"{path}: 'detection' has no 'condition'")
    selections = [k for k in detection if k != "condition"]
    if not selections:
        errors.append(f"{path}: 'detection' has no selection blocks")

if errors:
    print("FAIL - Sigma validation errors:")
    for err in errors:
        print(f"  - {err}")
    sys.exit(1)

print(f"OK - validated {len(rules)} Sigma rule(s):")
for path in rules:
    print(f"  - {path}")
