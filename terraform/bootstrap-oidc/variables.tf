variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "github_org" {
  type    = string
  default = "Tigranhambardzumyan"
}

variable "github_repo" {
  type    = string
  default = "opsfleet-tech-assignment"
}

variable "create_oidc_provider" {
  description = "Set false if the GitHub OIDC provider already exists in this account"
  type        = bool
  default     = true
}
