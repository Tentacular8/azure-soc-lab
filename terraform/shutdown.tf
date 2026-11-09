# Auto-shutdown schedules for the Phase 2 victim VMs.
#
# WHY THIS EXISTS: three VMs left running cost about $10.70 a day, and the
# Azure budget alert cannot save you - Cost Management data lags 8 to 24 hours,
# so a VM forgotten on a Friday is roughly $32 gone before the email arrives.
# This is the only automatic brake in the lab. Everything else is discipline.
#
# This is an ADDITION to the Blueprint, not a substitution. See
# docs/deviations.md item 14.
#
# WHAT IT ACTUALLY DOES: Azure's auto-shutdown DEALLOCATES the VM, which is
# what stops compute billing. Shutting down from inside the guest OS does not -
# a stopped-but-allocated VM still bills. Storage keeps billing either way
# (~$24/month for the three disks); only destroying the VMs removes that.
#
# The schedule lives on the VM, so it survives a manual start: if you boot a VM
# at 09:00 it still shuts down at auto_shutdown_time that evening. A VM started
# AFTER the shutdown time is expected to run until the next day's trigger, since
# the schedule fires once daily rather than on a timer from boot - worth
# confirming on the first late session rather than trusting it. Either way,
# deallocate by hand at the end of a session; this is the backstop, not the
# routine.
#
# REQUIRES the Microsoft.DevTestLab resource provider (admin, once):
#   az provider register --namespace Microsoft.DevTestLab
# providers.tf sets resource_provider_registrations = "none", so Terraform will
# not register it for you - the apply fails with a "provider not registered"
# error instead, which is the correct behaviour for a scoped identity.

locals {
  # Keys are literal, so the map's shape is known at plan time even though the
  # VM ids are not. Empty map when either flag is off, which plans zero
  # schedules rather than an error about a VM that does not exist.
  shutdown_vms = var.enable_auto_shutdown && var.enable_victim_vms ? {
    DC01  = azurerm_windows_virtual_machine.dc01[0].id
    SRV01 = azurerm_windows_virtual_machine.srv01[0].id
    UBU01 = azurerm_linux_virtual_machine.ubu01[0].id
  } : {}
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "victims" {
  for_each = local.shutdown_vms

  virtual_machine_id    = each.value
  location              = var.location
  enabled               = true
  daily_recurrence_time = var.auto_shutdown_time
  timezone              = var.auto_shutdown_timezone

  # Required block. With no address configured the warning is switched off and
  # the shutdown still happens - the schedule does not depend on the notice.
  notification_settings {
    enabled         = var.auto_shutdown_notification_email != ""
    email           = var.auto_shutdown_notification_email != "" ? var.auto_shutdown_notification_email : null
    time_in_minutes = 30
  }
}

output "auto_shutdown" {
  description = "When the victim VMs shut themselves down, and whether anyone is told."
  value = var.enable_auto_shutdown && var.enable_victim_vms ? format(
    "%s %s daily, for: %s. Notification: %s",
    var.auto_shutdown_time,
    var.auto_shutdown_timezone,
    join(", ", keys(local.shutdown_vms)),
    var.auto_shutdown_notification_email != "" ? var.auto_shutdown_notification_email : "off"
  ) : "no schedules (enable_auto_shutdown or enable_victim_vms is off)"
}
