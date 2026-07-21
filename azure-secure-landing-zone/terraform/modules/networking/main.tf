# -----------------------------------------------------------------------------
# Networking module
#
# Creates a segmented VNet with one subnet per tier (app, data, management)
# and a dedicated NSG per subnet. Default posture is deny-inbound; only the
# rules explicitly defined below are allowed. The "data" subnet has no
# internet-facing rules at all — it should only ever be reached from "app".
# -----------------------------------------------------------------------------

resource "azurerm_virtual_network" "this" {
  name                = "vnet-${var.environment}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  address_space         = var.address_space
  tags                  = var.tags
}

resource "azurerm_subnet" "this" {
  for_each = var.subnet_config

  name                 = each.key
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [each.value]
}

# --- App subnet NSG: allow HTTPS in from the internet, deny everything else ---
resource "azurerm_network_security_group" "app" {
  name                = "nsg-app-${var.environment}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  tags                  = var.tags

  security_rule {
    name                       = "AllowHttpsInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# --- Data subnet NSG: only reachable from the app subnet, nothing from the internet ---
resource "azurerm_network_security_group" "data" {
  name                = "nsg-data-${var.environment}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  tags                  = var.tags

  security_rule {
    name                       = "AllowFromAppSubnet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "1433"
    source_address_prefix      = var.subnet_config["app"]
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# --- Management subnet NSG: RDP/SSH allowed only from a fixed jump-box range ---
resource "azurerm_network_security_group" "management" {
  name                = "nsg-management-${var.environment}"
  location             = var.location
  resource_group_name  = var.resource_group_name
  tags                  = var.tags

  security_rule {
    name                       = "AllowJumpboxOnly"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["22", "3389"]
    source_address_prefix      = "10.20.99.0/28"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

locals {
  nsg_map = {
    app        = azurerm_network_security_group.app.id
    data       = azurerm_network_security_group.data.id
    management = azurerm_network_security_group.management.id
  }
}

resource "azurerm_subnet_network_security_group_association" "this" {
  for_each = azurerm_subnet.this

  subnet_id                 = each.value.id
  network_security_group_id = local.nsg_map[each.key]
}
