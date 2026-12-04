module "vnet" {
  source                   = "Azure/network/azurerm"
  version                  = "~> 5.3"
  resource_group_name      = azurerm_resource_group.this.name
  resource_group_location  = var.location
  vnet_name                = "${var.prefix}-network"
  address_space       = var.address_space
  subnet_prefixes     = var.subnet_prefixes
  subnet_names        = var.subnet_names
  tags                = local.tags

  use_for_each = true
  depends_on   = [azurerm_resource_group.this]
}

# The module emits subnet ids as an ordered list keyed by sorted subnet name
# (use_for_each iterates the map in sorted-key order). Rebuild a name -> id map
# so we can reference subnets by name regardless of ordering.
locals {
  subnet_ids_by_name = zipmap(sort(var.subnet_names), module.vnet.vnet_subnets)
}
