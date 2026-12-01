locals {
  name = var.cluster_name
  azs  = slice(data.aws_availability_zones.available.names, 0, 3)

  # Non-critical (e.g. opsfleet-dev): Spot first (weight 100), On-Demand fallback (10).
  # Prod / critical: On-Demand only (no Spot).
  is_non_critical = can(regex("(?i)(dev|non-?prod|staging)", var.environment))

  node_pools = merge(
    {
      "x86-on-demand" = {
        arch     = "amd64"
        capacity = "on-demand"
        weight   = local.is_non_critical ? 10 : 100
      }
      "graviton-on-demand" = {
        arch     = "arm64"
        capacity = "on-demand"
        weight   = local.is_non_critical ? 10 : 100
      }
    },
    local.is_non_critical ? {
      "x86-spot" = {
        arch     = "amd64"
        capacity = "spot"
        weight   = 100
      }
      "graviton-spot" = {
        arch     = "arm64"
        capacity = "spot"
        weight   = 100
      }
    } : {}
  )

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
