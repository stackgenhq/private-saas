# Kubelet/agentpool managed identity created by the AKS module.
data "azurerm_user_assigned_identity" "agentpool_mi" {
  name                = "${var.cluster_name}-agentpool"
  resource_group_name = module.aks.node_resource_group
  depends_on          = [azurerm_resource_group.this, module.vnet, module.aks]
}

# Allow the AKS agentpool identity to read/write blob storage (Azure Blob CSI driver).
resource "azurerm_role_assignment" "blob_data_owner" {
  principal_id         = data.azurerm_user_assigned_identity.agentpool_mi.principal_id
  role_definition_name = "Storage Blob Data Owner"
  scope                = azurerm_storage_account.this.id
  depends_on           = [azurerm_storage_account.this, module.aks]
}

# Grant AKS cluster admin access to specified Azure AD users.
data "azuread_user" "admin_users" {
  for_each            = toset(var.aks_admin_users)
  user_principal_name = each.value
}

resource "azurerm_role_assignment" "aks_cluster_admin" {
  for_each             = data.azuread_user.admin_users
  principal_id         = each.value.object_id
  role_definition_name = "Azure Kubernetes Service Cluster Admin Role"
  scope                = module.aks.aks_id
}
