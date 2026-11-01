# Evidence conventions

Rules for every screenshot and evidence file in `docs/phase-*/evidence/`. Fix
these habits now: this repo goes public in the wrap-up phase, and retrofitting
naming or redaction across eight phases of images is miserable.

## Naming
`phase<N>-<NN>-<what-it-proves>.png`

- `phase0-01-azure-free-account-created.png`
- `phase0-04-defender-servers-plan2-trial.png`
- `phase1-03-nsg-deny-vnet-inbound.png`
- `phase2-07-mde-three-devices-onboarded.png`

Phase, then a two-digit sequence so files sort in build order, then what the
image *proves* — not what screen it is. The filename alone should tell a
reviewer why the image is in the repo.

Non-image evidence (a `terraform plan`, a KQL result, a Sysmon config) is a text
file in the same folder, named the same way: `phase1-02-terraform-plan.txt`.

## Redaction — before the file is saved
Black out or crop:

- Tenant ID and subscription ID
- Your sign-in email and display name
- Any public IP (the NAT gateway's address included)
- Workspace keys, agent keys, tokens, anything secret-shaped

Resource names, private IPs (10.30.x.x), region, SKU and VM names are fine and
should stay visible — they are what the evidence is proving.

Do it at capture time. Five seconds now, hours later.

## What makes a usable screenshot
- Capture the **result**, not the journey. One shot of the finished resource
  beats twelve shots of a wizard.
- Get the proof-bearing detail in frame: resource name, region and SKU for a
  resource; the query text *and* its result rows for a KQL query; the hostname
  inside the VM for a Bastion session.
- Crop hard. A 400px-tall crop of the relevant panel reads better than a
  full-screen capture the reader has to hunt through.
- Leave timestamps visible where they appear. They establish that the sequence
  happened in the order the documents claim.
- One claim per image. If a shot is proving two things, take two shots.

## Negative evidence counts double
A screenshot of something working proves you followed a runbook. A screenshot of
an unauthorised path being **refused** proves you understood the security model
and verified it. Capture both. The Phase 1 subnet-to-subnet denial and the
Phase 3 detections that fire are the most valuable images in the project.

## Format and size
PNG for screenshots, cropped. Keep individual files well under 1 MB; a cropped
panel is usually 50-200 KB. GitHub renders them inline, but a repo bloated with
full-resolution captures is unpleasant to clone.
