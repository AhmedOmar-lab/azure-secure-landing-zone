output "resource_group_name" {
  value = azurerm_resource_group.landing_zone.name
}

output "vnet_id" {
  value = module.networking.vnet_id
}

output "subnet_ids" {
  value = module.networking.subnet_ids
}

output "key_vault_uri" {
  value = module.keyvault.key_vault_uri
}

output "log_analytics_workspace_id" {
  value = module.monitoring.workspace_id
}

output "landing_zone_operator_role_id" {
  value = module.identity.custom_role_id
}
