##########################
# Core / resource group
##########################
variable "resource_group_name" {
  type        = string
  description = "Resource Group Name (created by this configuration)"
}

variable "prefix" {
  type        = string
  description = "The prefix used for network resources in this environment"
}

variable "location" {
  type        = string
  description = "Azure region for all resources"
}

variable "tags" {
  description = "A map of tags to assign to resources."
  type        = map(string)
  default     = {}
}

##########################
# AKS
##########################
variable "cluster_name" {
  type        = string
  description = "AKS cluster name in Azure"
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes version"
}

variable "nodepool_availability_zones" {
  type        = list(number)
  description = "Expected availability zones for the nodes"
  default     = [1]
}

variable "system_nodepool_type" {
  type        = string
  description = "System nodepool type"
  default     = "VirtualMachineScaleSets"
}

variable "system_nodepool_size" {
  type        = string
  description = "System nodepool VM size"
  default     = "Standard_D2as_v4"
}

variable "custom_nodepool_name" {
  type        = string
  description = "User nodepool name"
  default     = "nodepool"
}

variable "custom_nodepool_size" {
  type        = string
  description = "User nodepool VM size"
  default     = "Standard_B4ms"
}

variable "custom_nodepool_node_count" {
  type        = number
  description = "Number of nodes in the user nodepool"
  default     = 4
}

variable "custom_node_pool_labels" {
  type    = map(string)
  default = {}
}

variable "custom_node_pool_tags" {
  type    = map(string)
  default = {}
}

variable "custom_nodepool_2_name" {
  type        = string
  description = "Second user nodepool name (max 8 chars; AKS module appends a 4-char hash, total <= 12)"
  default     = "pool2"
}

variable "custom_nodepool_2_size" {
  type        = string
  description = "Second user nodepool VM size"
  default     = "Standard_B8ms"
}

variable "custom_nodepool_2_node_count" {
  type        = number
  description = "Number of nodes in the second user nodepool"
  default     = 2
}

variable "aks_admin_users" {
  type        = list(string)
  description = "List of Azure AD user emails to grant AKS cluster admin access"
  default     = []
}

##########################
# Networking
##########################
variable "address_space" {
  type        = string
  description = "VNet address space"
}

variable "subnet_prefixes" {
  type        = list(string)
  description = "Subnet prefixes (AKS subnets)"
}

variable "subnet_names" {
  type        = list(string)
  description = "Subnet names (AKS subnets)"
}

##########################
# Azure OpenAI
##########################
variable "create_openai" {
  type        = bool
  description = "Whether to create the Azure OpenAI account and model deployments. Set false to skip (create later after team confirmation)."
  default     = false
}

variable "openai_account_name" {
  type        = string
  description = "Azure OpenAI (cognitive account) name"
}

variable "openai_location" {
  type        = string
  description = "Region for the Azure OpenAI account (must support the requested models)"
  default     = "germanywestcentral"
}

##########################
# Storage account
##########################
variable "storage_account_name" {
  type        = string
  description = "General-purpose storage account name (backups / shared)"
}
