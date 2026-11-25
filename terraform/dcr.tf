# Telemetry pipeline: Azure Monitor Agent on the victim VMs, plus data
# collection rules that ship Sysmon (Windows) and syslog (Linux) into the
# Sentinel workspace.
#
# WHAT IS AND IS NOT HERE. This collects Sysmon (Windows) and syslog (Linux) as
# code: Azure Monitor Agent, a DCR per feed, and the associations. It does NOT
# collect Windows Security events.
#
# It was going to. The plan on 2026-11-25 was to pull SecurityEvent into code
# too, once the portal "Windows Security Events via AMA" connector showed as
# deprecated. Azure refused, and the refusal is worth recording:
#
#   InvalidOutputTable: Table for output stream 'Microsoft-SecurityEvent' is
#   not available ... ensure that the table exists before creating the rule.
#
# The SecurityEvent table only exists once the Security/SecurityInsights
# solution is active on the workspace, and activating that solution needs the
# Microsoft.OperationsManagement provider registered - a subscription-scope
# action the RG-scoped Terraform identity cannot perform. The portal Security
# Events connector provisions the table, the solution and the DCR together, so
# that feed belongs there after all. Sysmon and syslog have default tables
# (Event, Syslog), which is why they applied with no such prerequisite.
#
# So the split is back, for a concrete reason this time rather than caution:
# SecurityEvent via the portal connector (it provisions what code cannot reach
# under least privilege), everything else as code. See docs/deviations.md 18.
#
# All of this is gated behind enable_victim_vms, like the VMs it attaches to.

data "azurerm_log_analytics_workspace" "lab" {
  name                = "Sentinel-Logging"
  resource_group_name = data.azurerm_resource_group.lab.name
}

locals {
  win_vms = var.enable_victim_vms ? {
    DC01  = azurerm_windows_virtual_machine.dc01[0].id
    SRV01 = azurerm_windows_virtual_machine.srv01[0].id
  } : {}
  lin_vms = var.enable_victim_vms ? {
    UBU01 = azurerm_linux_virtual_machine.ubu01[0].id
  } : {}
}

# --- Azure Monitor Agent -----------------------------------------------------
# The agent that every DCR below relies on. One agent per VM serves all rules
# associated to it, so the SecurityEvent connector's own DCR reuses this agent
# rather than installing a second one.
resource "azurerm_virtual_machine_extension" "ama_win" {
  for_each                   = local.win_vms
  name                       = "AzureMonitorWindowsAgent"
  virtual_machine_id         = each.value
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorWindowsAgent"
  type_handler_version       = "1.0"
  automatic_upgrade_enabled  = true
  auto_upgrade_minor_version = true
}

resource "azurerm_virtual_machine_extension" "ama_lin" {
  for_each                   = local.lin_vms
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = each.value
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.0"
  automatic_upgrade_enabled  = true
  auto_upgrade_minor_version = true
}

# --- Sysmon DCR (Windows) ----------------------------------------------------
# Collects the Sysmon operational channel. The stream is Microsoft-Event, which
# lands in the `Event` table (NOT SecurityEvent, so NOT in the free benefit -
# which is exactly why the Sysmon config is filtered at the source, see
# phase2-09). The Phase 3 hunting query reads whatever table this actually
# populates; confirmed post-apply rather than assumed.
resource "azurerm_monitor_data_collection_rule" "sysmon" {
  name                = "dcr-sysmon"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location

  destinations {
    log_analytics {
      workspace_resource_id = data.azurerm_log_analytics_workspace.lab.id
      name                  = "sentinel"
    }
  }

  data_flow {
    streams      = ["Microsoft-Event"]
    destinations = ["sentinel"]
  }

  data_sources {
    windows_event_log {
      name           = "sysmon-operational"
      streams        = ["Microsoft-Event"]
      x_path_queries = ["Microsoft-Windows-Sysmon/Operational!*"]
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "sysmon" {
  for_each                = local.win_vms
  name                    = "dcr-sysmon-${each.key}"
  target_resource_id      = each.value
  data_collection_rule_id = azurerm_monitor_data_collection_rule.sysmon.id
}

# --- Linux syslog DCR --------------------------------------------------------
# auth, cron, daemon and the rest at WARNING and above. UBU01 is the Linux
# victim; this is its equivalent of the Windows event feed. Lands in Syslog.
resource "azurerm_monitor_data_collection_rule" "syslog" {
  name                = "dcr-syslog"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location

  destinations {
    log_analytics {
      workspace_resource_id = data.azurerm_log_analytics_workspace.lab.id
      name                  = "sentinel"
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog"]
    destinations = ["sentinel"]
  }

  data_sources {
    syslog {
      name           = "syslog"
      streams        = ["Microsoft-Syslog"]
      facility_names = ["auth", "authpriv", "cron", "daemon", "kern", "syslog"]
      log_levels     = ["Warning", "Error", "Critical", "Alert", "Emergency"]
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "syslog" {
  for_each                = local.lin_vms
  name                    = "dcr-syslog-${each.key}"
  target_resource_id      = each.value
  data_collection_rule_id = azurerm_monitor_data_collection_rule.syslog.id
}
