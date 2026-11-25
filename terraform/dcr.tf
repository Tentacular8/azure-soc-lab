# Telemetry pipeline: Azure Monitor Agent on the victim VMs, plus data
# collection rules that ship Sysmon (Windows) and syslog (Linux) into the
# Sentinel workspace.
#
# WHAT IS AND IS NOT HERE, AND WHY. This file does NOT collect Windows Security
# events (4624/4625/4769 and the rest). Those go through the Sentinel "Windows
# Security Events via AMA" connector, set up in the portal, for one concrete
# reason: that connector uses the Microsoft-SecurityEvent stream, which is the
# ONLY thing that triggers the Defender for Servers P2 free 500 MB/node/day
# ingestion benefit. Hand-building that stream in Terraform risks getting it
# subtly wrong and silently losing the benefit (= real money, noticed 8-24h
# later via the bill). The portal connector gets it right by construction.
# Recorded as docs/deviations.md item 18.
#
# So the split is: SecurityEvent via the portal (free-tier-sensitive, reliable),
# everything else - Sysmon and Linux syslog - as code here, where the table and
# cost are ours to control and nothing touches the free benefit.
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
