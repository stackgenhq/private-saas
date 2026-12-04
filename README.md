# Private SaaS

Infrastructure-as-code for deploying a private SaaS installation in your own cloud account.
Each stack provisions the base infrastructure an application needs: a Kubernetes cluster,
networking, storage and IAM. The application itself is deployed separately.

## Stacks

| Cloud | Stack | Guide |
|-------|-------|-------|
| AWS   | `aws/opsverse-eks-iam` | [README](aws/opsverse-eks-iam/README.md) |
| Azure | `azure/opsverse-aks`   | [README](azure/opsverse-aks/README.md) |
| Azure | `azure/stackgen-aks`   | [README](azure/stackgen-aks/README.md) |
| GCP   | `gcp/opsverse-gke`     | [README](gcp/opsverse-gke/README.md) |

Your deployment contact tells you which stack to use.

## Common prerequisites

- Terraform `>= 1.3` (or OpenTofu)
- The CLI for your cloud, signed in to the target account
- Remote storage for Terraform state (each stack's guide shows how to set it up)

## Layout

Each stack folder is self-contained: its own backend, variables and `vars.tfvars` example.
Run Terraform from inside the stack folder.
