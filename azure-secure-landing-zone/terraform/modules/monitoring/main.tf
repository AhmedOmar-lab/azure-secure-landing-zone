# -----------------------------------------------------------------------------
# Monitoring module
#
# A landing zone with NSGs and a Key Vault is only as good as its visibility.
# This module centralizes diagnostic logs from the VNet, each NSG, and the
# Key Vault into one Log Analytics workspace, so access attempts and network
# flow denials are queryable in one place instead of scattered per-resource.
# -----------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-lz-${var.environment}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  sku                   = "PerGB2018"
  retention_in_days     = var.log_retention_days
  tags                  = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "vnet" {
  name                       = "diag-vnet"
  target_resource_id         = var.vnet_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "VMProtectionAlerts"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "nsg" {
  for_each = var.nsg_ids

  name                       = "diag-nsg-${each.key}"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-keyvault"
  target_resource_id         = var.key_vault_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
