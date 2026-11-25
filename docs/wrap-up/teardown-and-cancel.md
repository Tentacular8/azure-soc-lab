# Teardown and cancellation checklist

**This is not optional and it is not an afterthought.** The subscription
outlives the credit. Anything still running when the credit lapses becomes a
charge on a real card, and a Defender plan left enabled bills per VM-hour the
moment its trial ends.

Work top to bottom. Resources must be destroyed BEFORE the subscription is
cancelled - a cancelled subscription cannot be managed.

## 1. Capture the last evidence first
Once this is torn down, none of it can be reconstructed.

- [ ] Final cost screenshot: Cost Management > Cost analysis, whole period
- [ ] Credit remaining, before it expires
- [ ] Any portal screenshot still missing from a phase's evidence folder
- [ ] Trial end dates (the Phase 0 open item - capture them even now)

## 2. Destroy what Terraform owns
```
cd terraform
terraform plan -destroy -out=teardown.tfplan      # READ IT
terraform apply teardown.tfplan
rm teardown.tfplan                                 # holds the password in cleartext
```
This takes the VNet, subnets, NSGs, Bastion, the VMs, the NAT gateway and the
analytics rules. It does **not** take the resource group or the Log Analytics
workspace: the group is a data source and the workspace was created by hand, on
purpose, so a destroy could never take Sentinel with it.

- [ ] `terraform destroy` completed
- [ ] `terraform state list` returns only `data.azurerm_resource_group.lab`

## 3. Delete what Terraform does not own
- [ ] Log Analytics workspace `Sentinel-Logging` (this removes Sentinel with it).
      Note: Azure soft-deletes workspaces for 14 days. That is fine - a
      soft-deleted workspace does not bill.
- [ ] The `SOC-Lab` resource group itself
- [ ] Verify nothing is left anywhere in the subscription:
```
az resource list -o table
```
      Empty output is the goal. Check the whole subscription, not just the
      resource group - anything created in the portal outside SOC-Lab lives
      elsewhere.

## 4. Turn off the things that bill per hour once a trial ends
- [ ] Defender for Cloud > Environment settings > subscription > set **every**
      plan to Off, Defender for Servers especially
- [ ] Microsoft 365 admin center > Billing > Your products > cancel the **E5
      trial** so it cannot roll into a paid subscription
- [ ] Entra ID: remove the `Terraform01` user if the lab is finished with
- [ ] Delete the budget and its alert (nothing left to watch)

## 5. The subscription itself
- [ ] Decide: leave it at pay-as-you-go with zero resources (costs nothing and
      keeps the tenant for a future lab), or cancel it outright
- [ ] If cancelling: Subscriptions > the subscription > Cancel subscription
- [ ] Check the payment method a week later. The final invoice lands after the
      billing period closes, not on the day of teardown

## 6. Publish
- [ ] Secret scan the whole history, not just the working tree:
```
git log --all -p | grep -niE "subscription|tenant|password|BEGIN OPENSSH|onmicrosoft" | head -40
```
      Read every hit. Redacted placeholders are fine; real values are not, and a
      value committed once lives in the history even if a later commit removes it.
- [ ] Re-check every screenshot in `docs/**/evidence/` for portal chrome
- [ ] Make the repo public
- [ ] Confirm the README renders correctly on GitHub

## 7. Record it
- [ ] Fill in "Torn down:" in every phase's `plan.md` close-out
- [ ] Final commit
