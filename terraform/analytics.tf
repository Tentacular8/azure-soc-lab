# Phase 4: Microsoft Sentinel scheduled analytics rules, deployed as code.
#
# These are the Phase 3 hunts promoted to standing detections. Source of truth
# is detections/sigma/*.yml; the KQL here mirrors detections/kql/*.kql. We deploy
# with Terraform rather than Sentinel Repositories on purpose - connecting a
# repo needs Owner on the subscription, and the Terraform identity is Contributor
# on one resource group (docs/phase-4-detection/plan.md, deviations.md item 17).
#
# Analytics rules do not bill, and they query data already ingested, so this
# phase costs ~$0 and does not need the VMs running. They depend on Sentinel
# being onboarded (sentinel.tf) and on the SecurityEvent feed (dcr.tf).
#
# The queries extract() several fields from the raw EventData XML because this
# workspace does not materialize them as SecurityEvent columns for 4769/4732
# (docs/phase-3-attack/test.md, Finding 1).

locals {
  kql_kerberoast = <<-KQL
    SecurityEvent
    | where EventID == 4769
    | extend ServiceName          = extract('ServiceName">([^<]+)', 1, EventData)
    | extend AccountName          = extract('TargetUserName">([^<]+)', 1, EventData)
    | extend TicketOptions        = extract('TicketOptions">([^<]+)', 1, EventData)
    | extend TicketEncryptionType = extract('TicketEncryptionType">([^<]+)', 1, EventData)
    | extend ClientIP             = extract('IpAddress">([^<]+)', 1, EventData)
    | where isnotempty(ServiceName) and ServiceName !endswith "$" and ServiceName != "krbtgt"
    | where TicketOptions == "0x40810000"
    | project TimeGenerated, Computer, ServiceName, AccountName, TicketEncryptionType, TicketOptions, ClientIP
  KQL

  kql_local_admin = <<-KQL
    SecurityEvent
    | where EventID == 4732
    | where TargetUserName =~ "Administrators"
    | extend MemberName = extract('MemberName">([^<]+)', 1, EventData)
    | extend MemberSid  = extract('MemberSid">([^<]+)', 1, EventData)
    | project TimeGenerated, Computer, Actor = SubjectUserName, Group = TargetUserName, MemberName, MemberSid
  KQL
}

resource "azurerm_sentinel_alert_rule_scheduled" "kerberoast" {
  name                       = "soc-lab-kerberoast-4769"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.lab.id
  display_name               = "Kerberoasting - TGS requested for a user-account SPN"
  description                = "A Kerberos service ticket (4769) was requested for a user-account SPN with roast-style ticket options (0x40810000). Computer accounts and krbtgt are excluded. Fired in Phase 3 against svc_sql (AES256, so not RC4-dependent)."
  severity                   = "High"
  enabled                    = true

  query            = local.kql_kerberoast
  query_frequency  = "PT1H"
  query_period     = "PT1H"
  trigger_operator = "GreaterThan"
  trigger_threshold = 0

  tactics    = ["CredentialAccess"]
  techniques = ["T1558"]

  entity_mapping {
    entity_type = "Account"
    field_mapping {
      identifier  = "Name"
      column_name = "AccountName"
    }
  }
  entity_mapping {
    entity_type = "Host"
    field_mapping {
      identifier  = "HostName"
      column_name = "Computer"
    }
  }
  entity_mapping {
    entity_type = "IP"
    field_mapping {
      identifier  = "Address"
      column_name = "ClientIP"
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.lab]
}

resource "azurerm_sentinel_alert_rule_scheduled" "local_admin_added" {
  name                       = "soc-lab-local-admin-added-4732"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.lab.id
  display_name               = "Member added to local Administrators group"
  description                = "A member was added to the local Administrators group (4732). Fired in Phase 3 on a rogue admin created with native net.exe (T1136.001)."
  severity                   = "Medium"
  enabled                    = true

  query             = local.kql_local_admin
  query_frequency   = "PT1H"
  query_period      = "PT1H"
  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  tactics    = ["Persistence", "PrivilegeEscalation"]
  techniques = ["T1136"]

  entity_mapping {
    entity_type = "Account"
    field_mapping {
      identifier  = "Name"
      column_name = "Actor"
    }
  }
  entity_mapping {
    entity_type = "Host"
    field_mapping {
      identifier  = "HostName"
      column_name = "Computer"
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.lab]
}
