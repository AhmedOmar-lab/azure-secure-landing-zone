# -----------------------------------------------------------------------------
# Key Vault module
#
# RBAC-authorized (not access-policy based) so permissions stay consistent
# with the rest of the landing zone's identity model. Soft delete and purge
# protection are always on — a Key Vault without purge protection can be
# permanently deleted by anyone with delete rights, which defeats the point
# of storing secrets there in the first place.
# -----------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "this" {
  name                = "kv-lz-${var.environment}-${substr(md5(var.resource_group_name), 0, 6)}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  tenant_id             = var.tenant_id
  sku_name              = "standard"

  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 90

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

resource "azurerm_role_assignment" "secrets_reader" {
  for_each = toset(var.key_vault_secrets_readers)

  scope              = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = each.value
}
