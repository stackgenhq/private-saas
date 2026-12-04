locals {
  tags = merge(var.tags, {
    "IAC_Repo"     = "https://github.com/stackgenhq/private-saas"
    "IAC_Location" = "azure/stackgen-aks"
    "purpose"      = "stackgen_private_saas"
    "supported_by" = "support@stackgen.com"
  })
}

##########################
# Resource group
##########################
resource "azurerm_resource_group" "this" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

##########################
# AKS
##########################
module "aks" {
  source               = "Azure/aks/azurerm"
  version              = "~> 10.2"
  resource_group_name  = azurerm_resource_group.this.name
  location             = var.location
  kubernetes_version   = var.kubernetes_version
  orchestrator_version = var.kubernetes_version
  prefix               = "tf"
  cluster_name         = var.cluster_name
  network_plugin       = "azure"
  vnet_subnet          = { id = local.subnet_ids_by_name[var.subnet_names[0]] }
  os_disk_size_gb      = 128

  # The AKS module requires at least one "System" node pool which cannot scale to 0.
  agents_pool_name          = "sgsystempool"
  agents_count              = 1
  agents_min_count          = 0
  agents_max_count          = 0
  agents_availability_zones = var.nodepool_availability_zones
  agents_type               = var.system_nodepool_type
  agents_size               = var.system_nodepool_size

  only_critical_addons_enabled = true

  agents_tags = {
    "Agent" = "defaultnodepoolagent"
  }

  network_policy                    = "azure"
  rbac_aad                          = true
  log_analytics_workspace_enabled   = false
  role_based_access_control_enabled = true

  # AKS enables the OIDC issuer and it cannot be disabled afterwards; keep it on.
  oidc_issuer_enabled = true

  # Storage CSI drivers. The module only emits the storage_profile block when
  # storage_profile_enabled = true; otherwise AKS's own defaults apply (disk +
  # file CSI on, blob CSI OFF). StackGen needs the Azure Blob CSI driver for the
  # shared RWX blob volume (storage-stackgen / blob-pv-stackgen, protocol=fuse) —
  # without it those pods hang in ContainerCreating ("blob.csi.azure.com ...
  # failed to attach"). Enabling the profile keeps disk/file/snapshot on (their
  # sub-toggles default to true) and adds the blob driver.
  storage_profile_enabled             = true
  storage_profile_blob_driver_enabled = true

  node_pools = {
    custom_node_pool = {
      name                   = var.custom_nodepool_name
      vm_size                = var.custom_nodepool_size
      orchestrator_version   = var.kubernetes_version
      os_disk_size_gb        = 60
      enable_auto_scaling    = false
      node_count             = var.custom_nodepool_node_count
      min_count              = 0
      max_count              = 0
      zones                  = []
      enable_node_public_ip  = false
      node_labels            = var.custom_node_pool_labels
      tags                   = var.custom_node_pool_tags
      enable_host_encryption = false
      max_pods               = 50
      vnet_subnet            = { id = local.subnet_ids_by_name[var.subnet_names[1]] }
      upgrade_settings = {
        max_surge                     = "10%"
        drain_timeout_in_minutes      = 0
        node_soak_duration_in_minutes = 0
      }
    },
    custom_node_pool_2 = {
      name                   = var.custom_nodepool_2_name
      vm_size                = var.custom_nodepool_2_size
      orchestrator_version   = var.kubernetes_version
      os_disk_size_gb        = 60
      enable_auto_scaling    = false
      node_count             = var.custom_nodepool_2_node_count
      min_count              = 0
      max_count              = 0
      zones                  = []
      enable_node_public_ip  = false
      node_labels            = var.custom_node_pool_labels
      tags                   = var.custom_node_pool_tags
      enable_host_encryption = false
      max_pods               = 50
      vnet_subnet            = { id = local.subnet_ids_by_name[var.subnet_names[1]] }
      upgrade_settings = {
        max_surge                     = "10%"
        drain_timeout_in_minutes      = 0
        node_soak_duration_in_minutes = 0
      }
    },
  }

  depends_on = [module.vnet]
}

##########################
# Kubeconfig
##########################
resource "local_file" "kubeconfig" {
  depends_on = [module.aks]
  filename   = "${path.module}/kubeconfig"
  content    = module.aks.kube_config_raw

  lifecycle {
    # Avoid replacement when AKS rotates kube_config_raw (e.g. cert rotation)
    ignore_changes = [content]
  }
}

##########################
# Azure OpenAI
##########################
resource "azurerm_cognitive_account" "openai" {
  count                         = var.create_openai ? 1 : 0
  name                          = var.openai_account_name
  location                      = var.openai_location
  resource_group_name           = azurerm_resource_group.this.name
  kind                          = "OpenAI"
  sku_name                      = "S0"
  public_network_access_enabled = false

  tags = local.tags
}

resource "azurerm_cognitive_deployment" "gpt41" {
  count                = var.create_openai ? 1 : 0
  name                 = "gpt-4-1"
  cognitive_account_id = azurerm_cognitive_account.openai[0].id

  model {
    format  = "OpenAI"
    name    = "gpt-4.1"
    version = "2025-04-14"
  }

  scale {
    type     = "GlobalStandard"
    capacity = 5000
  }
}

resource "azurerm_cognitive_deployment" "embedding" {
  count                = var.create_openai ? 1 : 0
  name                 = "text-embedding-3-large"
  cognitive_account_id = azurerm_cognitive_account.openai[0].id

  model {
    format  = "OpenAI"
    name    = "text-embedding-3-large"
    version = "1"
  }

  scale {
    type     = "GlobalStandard"
    capacity = 10000
  }
}
