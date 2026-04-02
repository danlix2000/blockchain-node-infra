data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

locals {
  # Scope ChangeResourceRecordSets to the specific zone. When zone_id is empty,
  # use a placeholder ARN that matches nothing (no wildcard fallback).
  route53_zone_arn = var.route53_zone_id != "" ? "arn:aws:route53:::hostedzone/${trimspace(var.route53_zone_id)}" : "arn:aws:route53:::hostedzone/PLACEHOLDER"
}

# -----------------------------------------------------------------------------
# IAM Instance Profile - Route 53 access for Certbot DNS-01 challenge
# -----------------------------------------------------------------------------

resource "aws_iam_role" "haproxy" {
  name = "${var.project_name}-haproxy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_policy" "route53_certbot" {
  name        = "${var.project_name}-haproxy-route53-certbot"
  description = "Certbot DNS-01 challenge via Route 53 (HAProxy LB)"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:GetChange"]
        Resource = "arn:aws:route53:::change/*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListHostedZones", "route53:ListHostedZonesByName"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ChangeResourceRecordSets"]
        Resource = local.route53_zone_arn
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "route53_certbot" {
  role       = aws_iam_role.haproxy.name
  policy_arn = aws_iam_policy.route53_certbot.arn
}

resource "aws_iam_instance_profile" "haproxy" {
  name = "${var.project_name}-haproxy"
  role = aws_iam_role.haproxy.name
  tags = var.tags
}

# -----------------------------------------------------------------------------
# EC2 Instances (lightweight - root volume only, no data EBS)
# -----------------------------------------------------------------------------

resource "aws_instance" "haproxy" {
  for_each = var.haproxy_nodes

  ami                         = data.aws_ami.ubuntu.id
  instance_type               = each.value.instance_type
  subnet_id                   = each.value.subnet_id
  vpc_security_group_ids      = var.vpc_security_group_ids[each.key]
  key_name                    = var.key_name
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.haproxy.name

  root_block_device {
    volume_size = each.value.root_volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = merge(var.tags, {
    Name = each.value.name
    Role = "haproxy-lb"
  })
}

# -----------------------------------------------------------------------------
# Elastic IPs (always assigned for HAProxy - Route 53 needs stable IPs)
# -----------------------------------------------------------------------------

resource "aws_eip" "haproxy" {
  for_each = var.haproxy_nodes

  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${each.value.name}-eip"
    Role = "haproxy-lb"
  })
}

resource "aws_eip_association" "haproxy" {
  for_each = var.haproxy_nodes

  instance_id   = aws_instance.haproxy[each.key].id
  allocation_id = aws_eip.haproxy[each.key].id
}
