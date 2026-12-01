###############################################
# Shared Transit Gateway
# - opsfleet-dev creates TGW + OpenVPN path into prod VPC
# - opsfleet-prod attaches to the same TGW
###############################################

resource "aws_ec2_transit_gateway" "this" {
  count = var.create_transit_gateway ? 1 : 0

  description                     = "Opsfleet shared TGW (dev OpenVPN -> prod VPC)"
  amazon_side_asn                 = var.transit_gateway_asn
  default_route_table_association = "enable"
  default_route_table_propagation = "enable"
  dns_support                     = "enable"
  vpn_ecmp_support                = "enable"

  tags = merge(local.tags, { Name = var.transit_gateway_name })
}

data "aws_ec2_transit_gateway" "shared" {
  count = var.create_transit_gateway ? 0 : 1

  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "tag:Name"
    values = [var.transit_gateway_name]
  }
}

locals {
  transit_gateway_id = var.create_transit_gateway ? aws_ec2_transit_gateway.this[0].id : (
    (var.transit_gateway_id != "" && var.transit_gateway_id != "none") ? var.transit_gateway_id : data.aws_ec2_transit_gateway.shared[0].id
  )
}

resource "aws_ec2_transit_gateway_vpc_attachment" "this" {
  subnet_ids         = module.vpc.private_subnets
  transit_gateway_id = local.transit_gateway_id
  vpc_id             = module.vpc.vpc_id

  dns_support  = "enable"
  ipv6_support = "disable"

  tags = merge(local.tags, { Name = "${local.name}-tgw-attachment" })
}

# Route from this VPC toward the peer env over TGW (private route tables)
resource "aws_route" "to_peer_via_tgw" {
  count = length(module.vpc.private_route_table_ids)

  route_table_id         = module.vpc.private_route_table_ids[count.index]
  destination_cidr_block = var.peer_vpc_cidr
  transit_gateway_id     = local.transit_gateway_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.this]
}

# Also advertise peer CIDR on public RTs so OpenVPN (public subnet) can reach prod
resource "aws_route" "public_to_peer_via_tgw" {
  count = var.enable_openvpn ? length(module.vpc.public_route_table_ids) : 0

  route_table_id         = module.vpc.public_route_table_ids[count.index]
  destination_cidr_block = var.peer_vpc_cidr
  transit_gateway_id     = local.transit_gateway_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.this]
}


