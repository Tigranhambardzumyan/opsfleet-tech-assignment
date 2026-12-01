# Bootstrap: GitHub Actions OIDC IAM roles

One-time setup (run with local AWS admin credentials — chicken/egg before CI works).

Creates:
- GitHub OIDC provider (`token.actions.githubusercontent.com`) if missing
- IAM role `opsfleet-github-actions-dev` (trusted for environment `opsfleet-dev`)
- IAM role `opsfleet-github-actions-prod` (trusted for environment `opsfleet-prod`)

```bash
cd terraform/bootstrap-oidc
terraform init
terraform apply

# Then wire role ARNs into GitHub Environment secrets:
terraform output -raw set_github_secrets_commands
# or run the printed gh secret set commands
```

If the OIDC provider already exists:

```bash
terraform apply -var="create_oidc_provider=false"
```
