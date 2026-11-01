# Phase template

Every phase gets **three files** in `docs/phase-N-.../`, written at three
different times. The split is the point: it is the evidence that the work was
planned before it was built and verified after.

| File | When | Purpose |
| --- | --- | --- |
| `plan.md` | BEFORE touching the tenant | objective, what will be created, why, expected cost, teardown |
| `build.md` | WHILE building | one row per resource, what broke, what it actually cost |
| `test.md` | AFTER building | one row per claim, each with evidence; then the checkpoint |

Screenshots and evidence files go in `evidence/` and follow
`docs/evidence-conventions.md`. No secrets in any of the three: no passwords,
keys, tenant IDs or subscription IDs.

---

## plan.md

```markdown
# Phase N: <name>

## Plan (write BEFORE building anything in the tenant)
- Objective:
- Resources to create:
- Design decision and why:
- Expected cost and lab hours:
- Teardown method:

## Close out (write at the end of the phase)
- Learned:
- Open items:
- Torn down: deallocated / destroyed on <date>
```

---

## build.md

```markdown
# Phase N: <name> - build record

## Resources built
| Resource | How created | Key config (no secrets) | Evidence |
| --- | --- | --- | --- |

## What went wrong
| Symptom | Cause | Fix | Evidence |
| --- | --- | --- | --- |

## Actual cost
| Date | What | Cost |
| --- | --- | --- |
```

The **What went wrong** table is the most valuable section in the repo. A
documented failure and its diagnosis shows troubleshooting ability; a clean run
only shows that a runbook was followed. Record the small ones too.

---

## test.md

```markdown
# Phase N: <name> - test record

## Tests
| Test / technique | ATT&CK ID | Expected | Actual | Evidence | Pass? |
| --- | --- | --- | --- | --- | --- |

## Checkpoint
- [ ] (copy the checkpoint list from this phase's runbook)
```

Drop the `ATT&CK ID` column for phases with no attack technique (0 and 1). Every
row is a claim with a file behind it in `evidence/`. Include the tests that
failed first and the negative tests that are supposed to fail - a blocked path
that is correctly refused is a passing test.
