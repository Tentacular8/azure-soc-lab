# Onboard Microsoft Sentinel to the workspace.
#
# This should have happened in Phase 0. The Defender portal showed a Sentinel
# experience and the build record called it done, but the ARM onboarding state
# never existed - confirmed 2026-11-25 when the SecurityInsights APIs returned
# "Microsoft Sentinel was not found on the workspace". Enabling Sentinel in the
# Defender portal did not create the classic onboarding resource, so every
# SecurityInsights-gated thing silently did not work: the SecurityEvent table
# would not provision, Content Hub solutions had nothing to attach to, and the
# Phase 4 analytics rules would have failed the same way.
#
# Onboarding activates the SecurityInsights solution on the workspace, which is
# one of the two solutions the SecurityEvent table requires to become active.
# See docs/deviations.md item 19.
resource "azurerm_sentinel_log_analytics_workspace_onboarding" "lab" {
  workspace_id = data.azurerm_log_analytics_workspace.lab.id
}
