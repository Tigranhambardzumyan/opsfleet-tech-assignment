# Partial backend config — real values come from CI / local backend.hcl
# Example:
#   terraform init -backend-config=backend.hcl
#
# backend.hcl (do not commit):
#   bucket         = "opsfleet-tfstate-<account>"
#   key            = "opsfleet/<environment>/terraform.tfstate"
#   region         = "us-east-1"
#   dynamodb_table = "opsfleet-tf-locks"
#   encrypt        = true

terraform {
  backend "s3" {}
}
