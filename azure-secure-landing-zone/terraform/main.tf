# -----------------------------------------------------------------------------
# Secure Azure Landing Zone — root module
#
# Wires together networking, identity, key vault, and monitoring into a
# baseline environment that follows least-privilege and defense-in-depth
# principles by default. See README.md for the design rationale behind
# each decision.
# -----------------------------------------------------------------------------

resource "azurerm_resource_group" "landing_zone" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

module "networking" {
  source = "./modules/networking"

  resource_group_name = azurerm_resource_group.landing_zone.name
  location             = azurerm_resource_group.landing_zone.location
  environment           = var.environment
  address_space         = var.address_space
  subnet_config         = var.subnet_config
  tags                  = var.tags
}

module "identity" {
  source = "./modules/identity"

  resource_group_id      = azurerm_resource_group.landing_zone.id
  subscription_id_scope  = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  landing_zone_operators = var.landing_zone_operators
}

module "keyvault" {
  source = "./modules/keyvault"

  resource_group_name      = azurerm_resource_group.landing_zone.name
  location                  = azurerm_resource_group.landing_zone.location
  environment                = var.environment
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  key_vault_secrets_readers  = var.key_vault_secrets_readers
  tags                        = var.tags
}

module "monitoring" {
  source = "./modules/monitoring"

  resource_group_name = azurerm_resource_group.landing_zone.name
  location              = azurerm_resource_group.landing_zone.location
  environment            = var.environment
  log_retention_days     = var.log_retention_days
  vnet_id                = module.networking.vnet_id
  nsg_ids                 = module.networking.nsg_ids
  key_vault_id            = module.keyvault.key_vault_id
  tags                    = var.tags
}

data "azurerm_client_config" "current" {}
