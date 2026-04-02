# =============================================================================
# HA Region Module - Avalanche
# =============================================================================
# Composes network + compute + compute-haproxy for a single region.
# Creates ansible_host resources for both backend and HAProxy nodes.
# Outputs HAProxy endpoints for the ha-dns module.
#
# Key differences from ha-region (Ethereum):
#   - AvalancheGo is a single process (no EL/CL split)
#   - P2P staking port 9651 is open (peer validator communication)
#   - HTTP API port is 9650 (not 8545/8546) - custom internal SG created here

# -----------------------------------------------------------------------------
# Network (VPC, Subnets, Security Groups)
# -----------------------------------------------------------------------------

module "network" {
  source = "../network"

  project_name      = var.project_name
  vpc_cidr          = var.vpc_cidr
  subnet_cidrs      = var.subnet_cidrs
  azs               = var.azs
  allowed_ssh_cidrs = var.allowed_ssh_cidrs
  p2p_allowed_cidrs = var.p2p_allowed_cidrs
  # Avalanche uses port 9650, not 8545/8546 - we create our own internal RPC SG
  enable_internal_rpc = false
  tags                = var.tags
}

# -----------------------------------------------------------------------------
# Internal RPC Security Group (Avalanche-specific: port 9650)
# -----------------------------------------------------------------------------
# Allows HAProxy LB instances to reach AvalancheGo HTTP API over the VPC.
# AvalancheGo serves HTTP and WebSocket on port 9650.

resource "aws_security_group" "internal_rpc_avax" {
  name        = "${var.project_name}-internal-rpc-avax"
  description = "Internal RPC access from VPC for AvalancheGo (9650)"
  vpc_id      = module.network.vpc_id

  ingress {
    description = "AvalancheGo HTTP API + WebSocket"
    from_port   = 9650
    to_port     = 9650
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-internal-rpc-avax"
  })
}

# -----------------------------------------------------------------------------
# Backend Avalanche Nodes
# -----------------------------------------------------------------------------

locals {
  # Generate backend node map from count with round-robin subnet placement
  nodes_with_config = {
    for i in range(var.node_count) : "node-${i + 1}" => {
      name                   = "${var.region}-${var.chain}-${var.network}-node-${i + 1}"
      role                   = var.chain
      node_type              = var.node_type
      execution_client       = "avalanchego"
      consensus_client       = "avalanchego"
      instance_type          = var.node_instance_type
      root_volume_size_gb    = var.node_root_volume_size_gb
      data_volume_size_gb    = var.node_data_volume_size_gb
      data_volume_type       = var.node_data_volume_type
      data_volume_iops       = var.node_data_volume_iops
      data_volume_throughput = var.node_data_volume_throughput
      data_device_name       = var.node_data_device_name
      associate_public_ip    = true
      associate_eip          = var.node_associate_eip
      subnet_id              = module.network.subnet_ids[i % length(var.subnet_cidrs)]
    }
  }

  # Avalanche: SSH + P2P staking (9651) + internal RPC (9650 from HAProxy)
  backend_sg_ids = [
    module.network.ssh_sg_id,
    module.network.p2p_sg_ids["avalanche"],
    aws_security_group.internal_rpc_avax.id,
  ]

  backend_node_sg_ids = {
    for k, v in local.nodes_with_config : k => local.backend_sg_ids
  }
}

module "compute" {
  source = "../compute"

  project_name           = var.project_name
  key_name               = var.key_name
  vpc_security_group_ids = local.backend_node_sg_ids
  nodes                  = local.nodes_with_config
  route53_zone_id        = var.route53_zone_id
  tags                   = var.tags
}

# -----------------------------------------------------------------------------
# HAProxy LB Nodes
# -----------------------------------------------------------------------------

locals {
  # Generate HAProxy node map from count with round-robin subnet placement
  haproxy_with_config = {
    for i in range(var.haproxy_count) : "haproxy-${i + 1}" => {
      name                = "${var.region}-${var.chain}-${var.network}-haproxy-${i + 1}"
      instance_type       = var.haproxy_instance_type
      root_volume_size_gb = var.haproxy_root_volume_size_gb
      subnet_id           = module.network.subnet_ids[i % length(var.subnet_cidrs)]
    }
  }

  haproxy_node_sg_ids = {
    for k, v in local.haproxy_with_config : k => [
      module.network.ssh_sg_id,
      module.network.haproxy_sg_id,
    ]
  }
}

module "compute_haproxy" {
  source = "../compute-haproxy"

  project_name           = "${var.project_name}-${var.region_slug}"
  key_name               = var.key_name
  vpc_security_group_ids = local.haproxy_node_sg_ids
  haproxy_nodes          = local.haproxy_with_config
  route53_zone_id        = var.route53_zone_id
  tags                   = var.tags
}

# -----------------------------------------------------------------------------
# Ansible Inventory - Backend Nodes
# -----------------------------------------------------------------------------

resource "ansible_host" "backend" {
  for_each = module.compute.instances

  name = each.value.name
  groups = distinct(compact([
    "chain_${var.chain}",
    "network_${var.network}",
    "platform_aws",
    "region_${var.region_slug}",
    "backend_${var.region_slug}",
    "node_${local.nodes_with_config[each.key].node_type}",
    "execution_avalanchego",
    "consensus_avalanchego",
    local.nodes_with_config[each.key].role,
  ]))
  variables = merge(
    {
      ansible_host      = each.value.effective_public_ip != "" ? each.value.effective_public_ip : each.value.private_ip
      private_ip        = each.value.private_ip
      node_type         = local.nodes_with_config[each.key].node_type
      execution_client  = "avalanchego"
      consensus_client  = "avalanchego"
      data_device       = local.nodes_with_config[each.key].data_device_name
      instance_name     = each.value.name
      availability_zone = each.value.availability_zone
      chain             = var.chain
      network           = var.network
      platform          = "aws"
      region            = var.region
      haproxy_enabled   = "false"
    },
    var.ssh_private_key_file != "" ? { ansible_ssh_private_key_file = var.ssh_private_key_file } : {}
  )
}

# -----------------------------------------------------------------------------
# Ansible Inventory - HAProxy LB Nodes
# -----------------------------------------------------------------------------

resource "ansible_host" "haproxy" {
  for_each = module.compute_haproxy.instances

  name = each.value.name
  groups = [
    "haproxy_lb",
    "platform_aws",
    "region_${var.region_slug}",
  ]
  variables = merge(
    {
      ansible_host          = each.value.eip_public_ip
      private_ip            = each.value.private_ip
      instance_name         = each.value.name
      availability_zone     = each.value.availability_zone
      chain                 = var.chain
      network               = var.network
      platform              = "aws"
      region                = var.region
      haproxy_backend_group = "backend_${var.region_slug}"
      haproxy_domain        = var.domain
    },
    var.ssh_private_key_file != "" ? { ansible_ssh_private_key_file = var.ssh_private_key_file } : {}
  )
}
