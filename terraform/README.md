# Opsfleet Terraform

Single Terraform root for **opsfleet-dev** and **opsfleet-prod**. Values come from **GitHub Environment** variables/secrets (`TF_VAR_*` in CI). No `.tfvars` are committed.

## Layout

| Path | Role |
|---|---|
| `*.tf` | VPC, EKS, Karpenter, OpenVPN, Transit Gateway |
| `backend.tf` | Partial S3 backend (config via `backend.hcl` or CI) |
| `backend.hcl.example` | Template for local remote state |
| `bootstrap-oidc/` | One-time GitHub OIDC IAM roles |
| `examples/` | Sample amd64 / arm64 Deployments |

## Environment differences (GitHub vars only)

| Variable | opsfleet-dev | opsfleet-prod |
|---|---|---|
| `ENABLE_OPENVPN` | `true` | `false` |
| `CREATE_TRANSIT_GATEWAY` | `true` | `false` |
| `VPC_CIDR` / `PEER_VPC_CIDR` | `10.0.0.0/16` ↔ `10.10.0.0/16` | swapped |
| `CLUSTER_NAME` / `COST_CENTER` | `*-dev` | `*-prod` |

## Required GitHub Environment configuration

**Secret**

- `AWS_ROLE_ARN` — IAM role from `bootstrap-oidc`

**Variables (Terraform)**

- `ENVIRONMENT`, `AWS_REGION`, `ECR_PUBLIC_REGION`
- `CLUSTER_NAME`, `CLUSTER_VERSION`, `VPC_CIDR`, `PEER_VPC_CIDR`
- `ENABLE_OPENVPN`, `CREATE_TRANSIT_GATEWAY`, `TRANSIT_GATEWAY_ID`, `TRANSIT_GATEWAY_NAME`, `TRANSIT_GATEWAY_ASN`
- `OPENVPN_INSTANCE_TYPE`, `OPENVPN_ALLOWED_CIDRS`
- `KARPENTER_CHART_VERSION`, `KARPENTER_CPU_LIMIT`
- `BOOTSTRAP_INSTANCE_TYPES`, `BOOTSTRAP_MIN_SIZE`, `BOOTSTRAP_MAX_SIZE`, `BOOTSTRAP_DESIRED_SIZE`
- `PROJECT_NAME`, `COST_CENTER`
- `TF_WORKING_DIR` (optional, default `terraform`)

**Variables (remote state)**

- `TF_STATE_BUCKET`
- `TF_STATE_KEY` (e.g. `opsfleet/opsfleet-dev/terraform.tfstate`)
- `TF_STATE_REGION`
- `TF_STATE_DYNAMODB_TABLE`

## AWS OIDC bootstrap

```bash
cd terraform/bootstrap-oidc
terraform init
terraform apply
terraform output -raw set_github_secrets_commands
```

If the OIDC provider already exists: `terraform apply -var="create_oidc_provider=false"`.

## Remote state

1. Create an encrypted S3 bucket and DynamoDB lock table (once, ideally in a shared account).
2. Copy `backend.hcl.example` → `backend.hcl` (gitignored) and fill in values.
3. Mirror the same values as GitHub Environment `TF_STATE_*` variables.

## Local usage

```bash
export TF_VAR_environment=opsfleet-dev
export TF_VAR_aws_region=us-east-1
# ... remaining TF_VAR_* matching the GitHub Environment

terraform -chdir=terraform init -backend-config=backend.hcl
terraform -chdir=terraform fmt -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CI

Workflow: `.github/workflows/terraform.yml`

- PRs / pushes touching `terraform/**` → `fmt`, `init`, `validate`, `plan` (default env `opsfleet-dev`)
- `workflow_dispatch` → choose environment + `plan` or `apply`
- Apply only via manual dispatch with `action=apply`
