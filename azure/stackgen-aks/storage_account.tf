resource "azurerm_storage_account" "this" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.this.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
  depends_on               = [azurerm_resource_group.this, module.aks]
  public_network_access_enabled = false
}

resource "azurerm_storage_container" "this" {
  name                  = "sgstoragecontainer"
  storage_account_name  = azurerm_storage_account.this.name
  container_access_type = "private"
  depends_on            = [azurerm_storage_account.this]
}
