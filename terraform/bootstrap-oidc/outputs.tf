output "oidc_provider_arn" {
  value = local.oidc_provider_arn
}

output "github_actions_role_arns" {
  value = { for k, r in aws_iam_role.github_actions : k => r.arn }
}

output "set_github_secrets_commands" {
  value = join("\n", [
    for env, role in aws_iam_role.github_actions :
    "gh secret set AWS_ROLE_ARN --env ${env} --body \"${role.arn}\""
  ])
}
