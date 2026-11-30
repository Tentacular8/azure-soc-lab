# Wrap-up

The phase that decides whether any of the rest counts. A reviewer spends two
minutes on this repo before deciding whether to spend twenty.

## Plan
- Objective: turn a working lab into a portfolio piece someone else can read,
  then shut it down without leaving a bill behind.
- Deliverables:
  1. **README rewritten** for a reader who has never seen the project. What it
     is, what was built, what was deliberately cut and why, what it cost, what
     went wrong. The Stack and Phases tables currently describe the eight-phase
     ambition - they must describe what exists.
  2. **ATT&CK coverage map** - the techniques run in Phase 3 against what was
     detected, including what was not. A map with honest gaps reads as
     competence; a map claiming full coverage reads as a copy.
  3. **Demo video** - a few minutes: the Terraform, a Bastion session, an attack
     running, the detection firing. Evidence that it worked, for anyone who will
     not clone a repo to find out.
  4. **Repo made public**, after a secret scan.
- Expected cost: $0.
- Teardown method: `docs/wrap-up/teardown-and-cancel.md`, which is the real
  deliverable of the final day.

## Honesty rules for the README
- Say which phases were cut and why. Scope control is a skill; silence looks
  like abandonment.
- Keep the "what went wrong" material. The B-series unavailability, the Bastion
  ordering race, the wrong service-tag comment, the DNS gap caught before it
  cost anything - those are the parts that show judgement. A flawless narrative
  shows only that a runbook was followed.
- No tenant IDs, subscription IDs, sign-in addresses or public IPs anywhere.

## Close out (written 2026-11-30)
- Learned:
  - Teardown is a deliverable, not an afterthought. The real work was ordering the
    destroy and getting past Azure refusing to delete extensions on a deallocated
    VM (dropped the extensions from state; the VM delete removed them).
  - The honest findings are what make the repo read as judgement rather than a
    followed runbook: the AES256 vs RC4 Kerberoast catch, the Sigma toolchain's
    negation bug, the Developer-Bastion outage and SKU swap, the Sentinel
    onboarding gap, the DNS ordering trap.
- Open items:
  - Demo video not recorded.
  - Repo kept private pending the owner's decision to make it public.
- Torn down: yes - 2026-11-30. `terraform destroy` (57 resources), workspace and
  resource group deleted, Defender plans set to Off, E5 trial left to lapse,
  subscription cancelled, Terraform identity removed. Git history was
  secret-scanned and the one throwaway password scrubbed.
