variable "environment" {
  description = "Deployment environment name (opsfleet-dev | opsfleet-prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "ecr_public_region" {
  description = "Region for ECR Public auth (must be us-east-1)"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "cluster_version" {
  description = "EKS Kubernetes version"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR for this environment VPC"
  type        = string
}

variable "peer_vpc_cidr" {
  description = "CIDR of the other environment VPC reachable over Transit Gateway"
  type        = string
}

variable "enable_openvpn" {
  description = "Deploy OpenVPN Access Server (dev only)"
  type        = bool
}

variable "create_transit_gateway" {
  description = "Create the shared Transit Gateway (true in opsfleet-dev)"
  type        = bool
}

variable "transit_gateway_id" {
  description = "Existing Transit Gateway ID override (optional). Empty = lookup by name tag."
  type        = string
  default     = ""
}

variable "transit_gateway_name" {
  description = "Name tag used to find/create the shared Transit Gateway"
  type        = string
}

variable "transit_gateway_asn" {
  description = "Amazon side ASN for Transit Gateway"
  type        = number
}

variable "openvpn_instance_type" {
  description = "EC2 instance type for OpenVPN Access Server"
  type        = string
}

variable "openvpn_allowed_cidrs" {
  description = "CIDRs allowed to reach OpenVPN (admin/VPN ports)"
  type        = list(string)
}

variable "karpenter_chart_version" {
  description = "Karpenter Helm chart version"
  type        = string
}

variable "karpenter_cpu_limit" {
  description = "CPU limit for each Karpenter NodePool"
  type        = number
}

variable "bootstrap_instance_types" {
  description = "Instance types for the managed node group that runs Karpenter"
  type        = list(string)
}

variable "bootstrap_min_size" {
  type = number
}

variable "bootstrap_max_size" {
  type = number
}

variable "bootstrap_desired_size" {
  type = number
}

variable "project_name" {
  description = "Project tag value"
  type        = string
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}

