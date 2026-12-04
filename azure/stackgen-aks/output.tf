##########################
# Resource group / network
##########################
output "resource_group" {
  value = azurerm_resource_group.this.name
}

output "vnet_id" {
  value = module.vnet.vnet_id
}

##########################
# AKS
##########################
output "aks_cluster_name" {
  value = var.cluster_name
}

output "kube_config" {
  value     = module.aks.kube_config_raw
  sensitive = true
}

output "get_credentials_command" {
  value = "az aks get-credentials --resource-group ${azurerm_resource_group.this.name} --name ${var.cluster_name} --admin"
}

##########################
# Azure OpenAI
##########################
output "openai_endpoint" {
  value = one(azurerm_cognitive_account.openai[*].endpoint)
}

output "openai_primary_key" {
  value     = one(azurerm_cognitive_account.openai[*].primary_access_key)
  sensitive = true
}

output "openai_secondary_key" {
  value     = one(azurerm_cognitive_account.openai[*].secondary_access_key)
  sensitive = true
}

output "openai_deployment_name" {
  value = one(azurerm_cognitive_deployment.gpt41[*].name)
}

output "openai_embedding_deployment_name" {
  value = one(azurerm_cognitive_deployment.embedding[*].name)
}

##########################
# Storage
##########################
output "storage_account_name" {
  value = azurerm_storage_account.this.name
}
