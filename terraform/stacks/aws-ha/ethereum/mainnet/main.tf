# =============================================================================
# HA Multi-Region Ethereum RPC Infrastructure
# =============================================================================
# Deploys a multi-region HA setup with:
#   - Per-region: VPC + backend blockchain nodes + HAProxy LBs
#   - Global: Route 53 latency-based routing + health checks
#
# Single `terraform apply` deploys everything across all regions.
# To add a new region: add provider alias in versions.tf + module block below.
# =============================================================================

# -----------------------------------------------------------------------------
# Regional Modules
# -----------------------------------------------------------------------------
# Each region gets its own VPC, backend nodes, and HAProxy instances.
# Provider aliases route resources to the correct AWS region.

module "us_east_1" {
  source    = "../../../../modules/ha-region"
  providers = { aws = aws }

  region      = "us-east-1"
  region_slug = "us_east_1"

  project_name = "${var.project_name}-us-east-1"
  chain        = var.chain
  network      = var.network
  tags         = var.tags

  vpc_cidr             = var.regions["us-east-1"].vpc_cidr
  subnet_cidrs         = var.regions["us-east-1"].subnet_cidrs
  azs                  = var.regions["us-east-1"].azs
  allowed_ssh_cidrs    = var.regions["us-east-1"].allowed_ssh_cidrs
  p2p_allowed_cidrs    = var.regions["us-east-1"].p2p_allowed_cidrs
  key_name             = var.regions["us-east-1"].key_name
  ssh_private_key_file = var.regions["us-east-1"].ssh_private_key_file
  route53_zone_id      = var.route53_zone_id
  domain               = var.domain

  node_count                  = var.regions["us-east-1"].node_count
  node_instance_type          = var.regions["us-east-1"].node_instance_type
  node_root_volume_size_gb    = var.regions["us-east-1"].node_root_volume_size_gb
  node_data_volume_size_gb    = var.regions["us-east-1"].node_data_volume_size_gb
  node_data_volume_type       = var.regions["us-east-1"].node_data_volume_type
  node_data_volume_iops       = var.regions["us-east-1"].node_data_volume_iops
  node_data_volume_throughput = var.regions["us-east-1"].node_data_volume_throughput
  node_data_device_name       = var.regions["us-east-1"].node_data_device_name
  node_associate_eip          = var.regions["us-east-1"].node_associate_eip
  node_type                   = var.regions["us-east-1"].node_type
  execution_client            = var.regions["us-east-1"].execution_client
  consensus_client            = var.regions["us-east-1"].consensus_client

  haproxy_count               = var.regions["us-east-1"].haproxy_count
  haproxy_instance_type       = var.regions["us-east-1"].haproxy_instance_type
  haproxy_root_volume_size_gb = var.regions["us-east-1"].haproxy_root_volume_size_gb
}

module "eu_west_1" {
  source    = "../../../../modules/ha-region"
  providers = { aws = aws.eu_west_1 }

  region      = "eu-west-1"
  region_slug = "eu_west_1"

  project_name = "${var.project_name}-eu-west-1"
  chain        = var.chain
  network      = var.network
  tags         = var.tags

  vpc_cidr             = var.regions["eu-west-1"].vpc_cidr
  subnet_cidrs         = var.regions["eu-west-1"].subnet_cidrs
  azs                  = var.regions["eu-west-1"].azs
  allowed_ssh_cidrs    = var.regions["eu-west-1"].allowed_ssh_cidrs
  p2p_allowed_cidrs    = var.regions["eu-west-1"].p2p_allowed_cidrs
  key_name             = var.regions["eu-west-1"].key_name
  ssh_private_key_file = var.regions["eu-west-1"].ssh_private_key_file
  route53_zone_id      = var.route53_zone_id
  domain               = var.domain

  node_count                  = var.regions["eu-west-1"].node_count
  node_instance_type          = var.regions["eu-west-1"].node_instance_type
  node_root_volume_size_gb    = var.regions["eu-west-1"].node_root_volume_size_gb
  node_data_volume_size_gb    = var.regions["eu-west-1"].node_data_volume_size_gb
  node_data_volume_type       = var.regions["eu-west-1"].node_data_volume_type
  node_data_volume_iops       = var.regions["eu-west-1"].node_data_volume_iops
  node_data_volume_throughput = var.regions["eu-west-1"].node_data_volume_throughput
  node_data_device_name       = var.regions["eu-west-1"].node_data_device_name
  node_associate_eip          = var.regions["eu-west-1"].node_associate_eip
  node_type                   = var.regions["eu-west-1"].node_type
  execution_client            = var.regions["eu-west-1"].execution_client
  consensus_client            = var.regions["eu-west-1"].consensus_client

  haproxy_count               = var.regions["eu-west-1"].haproxy_count
  haproxy_instance_type       = var.regions["eu-west-1"].haproxy_instance_type
  haproxy_root_volume_size_gb = var.regions["eu-west-1"].haproxy_root_volume_size_gb
}

# -----------------------------------------------------------------------------
# Route 53 - Latency-Based Routing + Health Checks
# -----------------------------------------------------------------------------
# Per-endpoint health checks + per-region calculated health checks +
# one latency-based A record per region. Route 53 returns the nearest
# healthy region's HAProxy IPs to the client.

module "dns" {
  source = "../../../../modules/ha-dns"

  domain          = var.domain
  route53_zone_id = var.route53_zone_id
  endpoints       = merge(module.us_east_1.haproxy_endpoints, module.eu_west_1.haproxy_endpoints)
  tags            = var.tags
}

# -----------------------------------------------------------------------------
# Ansible Inventory
# -----------------------------------------------------------------------------
# Single inventory file for all HA nodes across all regions.
# Use --limit to target specific regions or node types.

locals {
  inventory_filename  = "${var.chain}_${var.network}_${var.platform}_terraform_state.yml"
  inventory_directory = "${path.module}/../../../../../ansible/inventory"
}

resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/ansible_inventory.tmpl.yml", {
    chain         = var.chain
    network       = var.network
    platform_path = "aws-ha"
  })
  filename        = "${local.inventory_directory}/${local.inventory_filename}"
  file_permission = "0644"
}
