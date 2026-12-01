data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  repo       = "${var.github_org}/${var.github_repo}"

  environments = {
    "opsfleet-dev" = {
      role_name = "opsfleet-github-actions-dev"
    }
    "opsfleet-prod" = {
      role_name = "opsfleet-github-actions-prod"
    }
  }
}

# GitHub Actions OIDC provider (account-wide, create once)
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

locals {
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
}

resource "aws_iam_role" "github_actions" {
  for_each = local.environments

  name = each.value.role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = local.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${local.repo}:environment:${each.key}"
          }
        }
      }
    ]
  })

  tags = {
    Project     = "opsfleet-tech-assignment"
    ManagedBy   = "terraform"
    Environment = each.key
    Purpose     = "github-actions-oidc"
  }
}

# POC: broad permissions. Tighten for production.
resource "aws_iam_role_policy_attachment" "admin" {
  for_each = aws_iam_role.github_actions

  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

