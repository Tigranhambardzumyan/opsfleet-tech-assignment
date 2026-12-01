# Opsfleet Tech Assignment

Public deliverable for the Opsfleet DevOps assignment.

```text
.
├── architecture/   # Innovate Inc. cloud architecture design (AWS)
└── terraform/      # EKS + Karpenter POC (Spot / Graviton)
```

CI lives under `.github/` (GitHub Actions + OIDC). Configuration is driven by **GitHub Environments** `opsfleet-dev` and `opsfleet-prod` — no checked-in `.tfvars`.

| Path | What it covers |
|---|---|
| [`architecture/`](./architecture/) | Account layout, VPC, EKS, Aurora PostgreSQL, HLD diagrams |
| [`terraform/`](./terraform/) | Single Terraform stack for both environments |

## Quick start

1. Bootstrap AWS IAM roles for GitHub OIDC: [`terraform/bootstrap-oidc`](./terraform/bootstrap-oidc).
2. Set each environment’s secret `AWS_ROLE_ARN` and Terraform variables (see [`terraform/README.md`](./terraform/README.md)).
3. Create the S3/DynamoDB remote state backend and set `TF_STATE_*` environment variables.
4. Run the **Terraform** workflow (`plan` / `apply`) against `opsfleet-dev` or `opsfleet-prod`.
