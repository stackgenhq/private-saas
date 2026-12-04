# StackGen - Azure Private SaaS infrastructure

Terraform for the base Azure infrastructure of a StackGen private-SaaS deployment:
AKS, networking, storage and IAM.

This directory carries **infrastructure only**. Cluster bootstrap and the StackGen
application deployment are handled separately.

> [!NOTE]
> No managed PostgreSQL is provisioned here. Provide the database separately.

## What it provisions

- Resource group
- VNet + 2 subnets (Azure CNI): AKS system pool, AKS user pool
- AKS: 1 system pool (`Standard_D2as_v4`, tainted) + user pools (4x `Standard_B4ms`, 2x `Standard_B8ms`),
  with the Azure Blob CSI driver enabled
- Azure OpenAI (`gpt-4.1`, `text-embedding-3-large`) - optional, gated by `create_openai`
- Storage account + private container
- IAM: AKS agentpool identity -> Storage Blob Data Owner on the storage account;
  AKS Cluster Admin for the Azure AD users listed in `aks_admin_users`

## Prerequisites

- Terraform `>= 1.3` (or OpenTofu)
- Azure CLI, authenticated (`az login`) to the target subscription, with **Owner** on the subscription
  (role assignments are created). Reading `aks_admin_users` from Azure AD also needs directory read access.
- A storage account and container for Terraform state. For example:

  ```bash
  az group create --name <TFSTATE_RESOURCE_GROUP> --location <region>
  az storage account create --name <TFSTATE_STORAGE_ACCOUNT> --resource-group <TFSTATE_RESOURCE_GROUP> \
    --sku Standard_LRS --min-tls-version TLS1_2 --allow-blob-public-access false
  az storage container create --name tfstate --account-name <TFSTATE_STORAGE_ACCOUNT> --auth-mode login
  ```

  Then put those names in `backend.tf`.

## Configure

Edit `vars.tfvars` for your environment. At minimum:

- `location` (and `openai_location` if `create_openai = true`)
- `resource_group_name`, `prefix`, `cluster_name`
- `storage_account_name` (globally unique, 3-24 lowercase letters and digits)
- `address_space` / `subnet_prefixes` so they do not overlap existing VNets
- `aks_admin_users`

## Deploy

```bash
terraform init
terraform plan  -var-file=vars.tfvars -out aks-plan.tfplan
terraform apply aks-plan.tfplan
```

(OpenTofu: substitute `tofu` for `terraform`.)

### Get AKS credentials

```bash
az aks get-credentials --resource-group <resource_group_name> --name <cluster_name> --admin
```

A `kubeconfig` file is also written to this directory (git-ignored).

## Useful outputs

```bash
terraform output get_credentials_command
terraform output storage_account_name
terraform output openai_endpoint                # null unless create_openai = true
terraform output -raw openai_primary_key        # null unless create_openai = true
```

## Cleanup

```bash
terraform destroy -var-file=vars.tfvars
```
