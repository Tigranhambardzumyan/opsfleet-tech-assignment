###############################################
# OpenVPN Access Server — opsfleet-dev only
###############################################

data "aws_ami" "amazon_linux" {
  count = var.enable_openvpn ? 1 : 0

  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_security_group" "openvpn" {
  count = var.enable_openvpn ? 1 : 0

  name        = "${local.name}-openvpn"
  description = "OpenVPN Access Server"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "OpenVPN UDP"
    from_port   = 1194
    to_port     = 1194
    protocol    = "udp"
    cidr_blocks = var.openvpn_allowed_cidrs
  }

  ingress {
    description = "OpenVPN Admin / HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.openvpn_allowed_cidrs
  }

  ingress {
    description = "OpenVPN Admin UI"
    from_port   = 943
    to_port     = 943
    protocol    = "tcp"
    cidr_blocks = var.openvpn_allowed_cidrs
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.openvpn_allowed_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${local.name}-openvpn" })
}

resource "aws_instance" "openvpn" {
  count = var.enable_openvpn ? 1 : 0

  ami                         = data.aws_ami.amazon_linux[0].id
  instance_type               = var.openvpn_instance_type
  subnet_id                   = module.vpc.public_subnets[0]
  vpc_security_group_ids      = [aws_security_group.openvpn[0].id]
  associate_public_ip_address = true
  source_dest_check           = false

  user_data = <<-EOT
    #!/bin/bash
    set -euo pipefail
    # Placeholder bootstrap — replace with OpenVPN Access Server install steps / marketplace AMI as needed.
    echo "OpenVPN Access Server host for ${var.environment}" > /etc/motd
  EOT

  tags = merge(local.tags, { Name = "${local.name}-openvpn" })
}

resource "aws_eip" "openvpn" {
  count  = var.enable_openvpn ? 1 : 0
  domain = "vpc"

  tags = merge(local.tags, { Name = "${local.name}-openvpn-eip" })
}

resource "aws_eip_association" "openvpn" {
  count = var.enable_openvpn ? 1 : 0

  instance_id   = aws_instance.openvpn[0].id
  allocation_id = aws_eip.openvpn[0].id
}
