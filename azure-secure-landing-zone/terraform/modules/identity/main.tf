# -----------------------------------------------------------------------------
# Identity module
#
# Defines a custom "Landing Zone Operator" role instead of using a built-in
# Contributor/Owner assignment. The role can manage day-to-day resources
# inside the landing zone but cannot modify RBAC assignments, delete the
# resource group, or touch Key Vault access policies — those stay with
# platform/security admins. This is the RBAC equivalent of least privilege.
# -----------------------------------------------------------------------------

resource "azurerm_role_definition" "landing_zone_operator" {
  name        = "Landing Zone Operator"
  scope       = var.subscription_id_scope
  description = "Can manage compute, network, and storage resources within the landing zone. Cannot modify role assignments, delete the resource group, or manage Key Vault access policies."

  permissions {
    actions = [
      "Microsoft.Network/*/read",
      "Microsoft.Network/networkSecurityGroups/read",
      "Microsoft.Compute/*/read",
      "Microsoft.Compute/virtualMachines/*",
      "Microsoft.Storage/storageAccounts/read",
      "Microsoft.Resources/subscriptions/resourceGroups/read",
    ]
    not_actions = [
      "Microsoft.Authorization/*/write",
      "Microsoft.Authorization/*/delete",
      "Microsoft.Resources/subscriptions/resourceGroups/delete",
      "Microsoft.KeyVault/vaults/accessPolicies/write",
    ]
  }

  assignable_scopes = [
    var.subscription_id_scope,
  ]
}

resource "azurerm_role_assignment" "landing_zone_operators" {
  for_each = toset(var.landing_zone_operators)

  scope              = var.resource_group_id
  role_definition_id = azurerm_role_definition.landing_zone_operator.role_definition_resource_id
  principal_id        = each.value
}
