##########################
# Core / resource group
##########################
resource_group_name = "stackgen-deploy"
prefix              = "stackgen"
location            = "germanywestcentral"

##########################
# AKS
##########################
cluster_name       = "stackgen"
kubernetes_version = "1.35"

nodepool_availability_zones = [1]
system_nodepool_type        = "VirtualMachineScaleSets"
system_nodepool_size        = "Standard_D2as_v4"

custom_nodepool_name       = "nodepool"
custom_nodepool_size       = "Standard_B4ms"
custom_nodepool_node_count = 4

custom_node_pool_labels = { "cluster" = "stackgen", "env" = "prod" }
custom_node_pool_tags   = { "cluster" = "stackgen", "env" = "prod" }

# AKS module appends a 4-char hash; name + hash must be <= 12 chars (so name <= 8).
custom_nodepool_2_name       = "pool2"
custom_nodepool_2_size       = "Standard_B8ms"
custom_nodepool_2_node_count = 2

# Azure AD users (UPNs) to grant AKS cluster admin access.
aks_admin_users = [
  # "admin@<your-tenant>.onmicrosoft.com",
]

##########################
# Networking
##########################
# 2 subnets: AKS system pool and AKS user pool.
# Choose an address space that does not overlap existing VNets in your subscription.
address_space   = "10.243.0.0/16"
subnet_names    = ["stackgen-public-a", "stackgen-private-a"]
subnet_prefixes = ["10.243.0.0/18", "10.243.64.0/18"]

##########################
# Azure OpenAI
##########################
create_openai       = false
openai_account_name = "stackgen-openai"
openai_location     = "germanywestcentral"

##########################
# Storage account
##########################
# Must be globally unique: 3-24 lowercase letters and digits.
storage_account_name = "<uniquestorageaccount>"
