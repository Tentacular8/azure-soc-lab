# Telemetry pipeline: Azure Monitor Agent on the victim VMs, plus data
# collection rules that ship Sysmon (Windows) and syslog (Linux) into the
# Sentinel workspace.
#
# THIS COLLECTS EVERYTHING, SecurityEvent included. The plan was to collect
# Windows Security events through the portal "Windows Security Events via AMA"
# connector, because that connector sets the Microsoft-SecurityEvent stream that
# triggers the Defender for Servers P2 free 500 MB/node/day benefit. But that
# connector is a device-specific AMA connector, and the Defender portal now
# shows those as DEPRECATED (observed 2026-11-25). Microsoft's own direction is
# to manage the DCR directly.
#
# That removes the reason to split. This project's cost model already
# established the real trigger for the benefit: data arriving in the
# SecurityEvent table through the Microsoft-SecurityEvent STREAM, in a custom
# DCR. The stream name is the trigger, not the connector, so a Terraform DCR
# with streams = ["Microsoft-SecurityEvent"] qualifies exactly as the connector
# would have. Verified post-apply by checking the SecurityEvent table fills and
# the ingestion shows as benefited. Recorded as docs/deviations.md item 18.
#
# So all three feeds are code now: SecurityEvent and Sysmon (Windows) and syslog
# (Linux). What stays manual is only what the Terraform identity genuinely
# cannot reach - Entra ID tenant diagnostics and the subscription-scoped Azure
# Activity connector.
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

# --- Security Events DCR (Windows) -------------------------------------------
# The free-tier feed. streams = ["Microsoft-SecurityEvent"] is what lands this
# in the SecurityEvent table AND what makes the Defender for Servers P2 500 MB
# benefit apply, per this project's cost model.
#
# A focused x_path set, not "All" - "All" security auditing is gigabytes a day.
# These are the events the lab actually detects on, 4769 above all (a Kerberos
# service ticket request, the Kerberoasting signal in Phase 3), plus logons,
# TGT requests, privilege use and account changes.
resource "azurerm_monitor_data_collection_rule" "security_events" {
  name                = "dcr-security-events"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = var.location

  destinations {
    log_analytics {
      workspace_resource_id = data.azurerm_log_analytics_workspace.lab.id
      name                  = "sentinel"
    }
  }

  data_flow {
    streams      = ["Microsoft-SecurityEvent"]
    destinations = ["sentinel"]
  }

  data_sources {
    windows_event_log {
      name    = "security-events"
      streams = ["Microsoft-SecurityEvent"]
      x_path_queries = [
        "Security!*[System[(EventID=4624)]]", # successful logon
        "Security!*[System[(EventID=4625)]]", # failed logon
        "Security!*[System[(EventID=4648)]]", # explicit-credential logon
        "Security!*[System[(EventID=4672)]]", # special privileges assigned
        "Security!*[System[(EventID=4768)]]", # Kerberos TGT requested
        "Security!*[System[(EventID=4769)]]", # Kerberos service ticket - KERBEROASTING
        "Security!*[System[(EventID=4720)]]", # user account created
        "Security!*[System[(EventID=4726)]]", # user account deleted
        "Security!*[System[(EventID=4732)]]", # member added to a security group
        "Security!*[System[(EventID=4688)]]", # process creation
      ]
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "security_events" {
  for_each                = local.win_vms
  name                    = "dcr-secevent-${each.key}"
  target_resource_id      = each.value
  data_collection_rule_id = azurerm_monitor_data_collection_rule.security_events.id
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
