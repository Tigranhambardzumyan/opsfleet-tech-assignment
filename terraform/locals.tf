locals {
  name = var.cluster_name
  azs  = slice(data.aws_availability_zones.available.names, 0, 3)

  tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      ClusterName = local.name
      CostCenter  = var.cost_center
    },
    var.tags
  )
}
