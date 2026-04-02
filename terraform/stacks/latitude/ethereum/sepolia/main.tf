# -----------------------------------------------------------------------------
# Ethereum Node Infrastructure (Latitude.sh Bare Metal) - Sepolia
# -----------------------------------------------------------------------------

# Transform nodes variable to include computed values
locals {
  # Ansible inventory file naming
  inventory_filename  = "${var.chain}_${var.network}_${var.platform}_terraform_state.yml"
  inventory_directory = "${path.module}/../../../../../ansible/inventory"

  # Instance naming: {site}-{chain}-{network}-{node_key}
  # Example: chi-ethereum-sepolia-erigon-arch
  nodes_with_config = {
    for k, v in var.nodes : k => {
      name             = "${lower(v.site)}-${var.chain}-${var.network}-${k}"
      role             = try(v.role, var.chain)
      node_type        = try(v.node_type, k == "archive" ? "archive" : "full")
      execution_client = try(v.execution_client, (try(v.node_type, k == "archive" ? "archive" : "full") == "archive" ? "reth" : "geth"))
      consensus_client = try(v.consensus_client, (try(v.node_type, k == "archive" ? "archive" : "full") == "archive" ? "lighthouse" : "prysm"))
      latitude_id      = v.latitude_id
      latitude_label   = v.latitude_label
      plan             = v.plan
      site             = v.site
      operating_system = v.operating_system
      billing          = v.billing
      raid             = v.raid
      domain           = try(v.domain, "")
      data_device      = v.data_device
    }
  }
}

# Import pre-ordered servers into Terraform state
import {
  for_each = local.nodes_with_config
  to       = module.compute.latitudesh_server.node[each.key]
  id       = each.value.latitude_id
}

module "compute" {
  source = "../../../../modules/compute-latitude"

  project_id  = var.project_id
  ssh_key_ids = var.ssh_key_ids
  nodes       = local.nodes_with_config
  tags        = var.tags
}

# -----------------------------------------------------------------------------
# Route 53 DNS Records (Optional)
# -----------------------------------------------------------------------------
# Creates A records for nodes with a domain configured.
# Requires route53_zone_id and AWS credentials (env vars).

resource "aws_route53_record" "node" {
  for_each = {
    for k, v in local.nodes_with_config : k => v
    if v.domain != "" && var.route53_zone_id != ""
  }

  zone_id = var.route53_zone_id
  name    = each.value.domain
  type    = "A"
  ttl     = 300
  records = [module.compute.servers[each.key].primary_ipv4]
}

check "route53_zone_id_required_when_domains_used" {
  assert {
    condition     = length([for n in values(local.nodes_with_config) : n.domain if n.domain != ""]) == 0 || trimspace(var.route53_zone_id) != ""
    error_message = "route53_zone_id must be set when any node has a non-empty domain. Set it in terraform.tfvars or as a TFC workspace variable."
  }
}

# -----------------------------------------------------------------------------
# Ansible Inventory Plugin Configuration
# -----------------------------------------------------------------------------
# Auto-generates the terraform_provider inventory YAML so Ansible can read
# ansible_host resources directly from Terraform state via `terraform show`.

resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/ansible_inventory.tmpl.yml", {
    chain    = var.chain
    network  = var.network
    platform = var.platform
  })
  filename        = "${local.inventory_directory}/${local.inventory_filename}"
  file_permission = "0644"
}

resource "ansible_host" "node" {
  for_each = module.compute.servers

  name = each.value.name
  # Note: Do NOT add bare var.chain here. The chain name "ethereum" collides with
  # the Docker role name "ethereum", causing group_vars/ethereum/ to override
  # group_vars/erigon/ on Erigon nodes (Ansible alphabetical precedence).
  # Use chain_${var.chain} for chain-level grouping instead.
  groups = distinct(compact([
    "chain_${var.chain}",
    "network_${var.network}",
    "platform_${var.platform}",
    "node_${local.nodes_with_config[each.key].node_type}",
    "execution_${local.nodes_with_config[each.key].execution_client}",
    "consensus_${local.nodes_with_config[each.key].consensus_client}",
    local.nodes_with_config[each.key].role
  ]))
  variables = merge(
    {
      ansible_host     = each.value.primary_ipv4
      node_type        = local.nodes_with_config[each.key].node_type
      execution_client = local.nodes_with_config[each.key].execution_client
      consensus_client = local.nodes_with_config[each.key].consensus_client
      data_device      = local.nodes_with_config[each.key].data_device
      instance_name    = each.value.name
      site             = each.value.site
      plan             = each.value.plan
      server_id        = each.value.server_id
      latitude_label   = each.value.latitude_label
      chain            = var.chain
      network          = var.network
      platform         = var.platform
    },
    # HAProxy domain (required when haproxy_enabled is true, which is the default)
    local.nodes_with_config[each.key].domain != "" ? {
      haproxy_domain = local.nodes_with_config[each.key].domain
    } : {},
    { for k, v in var.tags : "tag_${k}" => v }
  )
}
