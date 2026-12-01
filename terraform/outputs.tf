output "environment" {
  value = var.environment
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "vpc_cidr" {
  value = var.vpc_cidr
}

output "transit_gateway_id" {
  value = local.transit_gateway_id
}

output "openvpn_public_ip" {
  value       = try(aws_eip.openvpn[0].public_ip, null)
  description = "OpenVPN Elastic IP (opsfleet-dev only)"
}

output "openvpn_instance_id" {
  value       = try(aws_instance.openvpn[0].id, null)
  description = "OpenVPN instance id (opsfleet-dev only)"
}
