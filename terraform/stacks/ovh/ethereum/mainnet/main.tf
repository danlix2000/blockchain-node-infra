# -----------------------------------------------------------------------------
# Ethereum Node Infrastructure (OVH Bare Metal)
# -----------------------------------------------------------------------------

locals {
  inventory_filename  = "${var.chain}_${var.network}_${var.platform}_terraform_state.yml"
  inventory_directory = "${path.module}/../../../../../ansible/inventory"

  # Instance naming: {site}-{chain}-{network}-{node_key}
  # Example: vin-ethereum-mainnet-full
  nodes_with_config = {
    for k, v in var.nodes : k => {
      name             = "${lower(v.site)}-${var.chain}-${var.network}-${k}"
      role             = try(v.role, var.chain)
      node_type        = try(v.node_type, k == "archive" ? "archive" : "full")
      execution_client = try(v.execution_client, (try(v.node_type, k == "archive" ? "archive" : "full") == "archive" ? "reth" : "geth"))
      consensus_client = try(v.consensus_client, (try(v.node_type, k == "archive" ? "archive" : "full") == "archive" ? "lighthouse" : "prysm"))
      service_name     = v.service_name
      server_model     = v.server_model
      site             = v.site
      os_template      = v.os_template
      skip_reinstall   = v.skip_reinstall
      domain           = try(v.domain, "")
      data_device      = v.data_device
    }
  }
}

# Import pre-ordered servers into Terraform state
import {
  for_each = local.nodes_with_config
  to       = module.compute.ovh_dedicated_server.node[each.key]
  id       = each.value.service_name
}

module "compute" {
  source = "../../../../modules/compute-ovh"

  ssh_public_key = var.ssh_public_key
  nodes          = local.nodes_with_config
  tags           = var.tags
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
  records = [module.compute.servers[each.key].ip]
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
      ansible_host     = each.value.ip
      node_type        = local.nodes_with_config[each.key].node_type
      execution_client = local.nodes_with_config[each.key].execution_client
      consensus_client = local.nodes_with_config[each.key].consensus_client
      data_device      = local.nodes_with_config[each.key].data_device
      instance_name    = each.value.name
      site             = each.value.site
      server_model     = each.value.server_model
      service_name     = each.value.service_name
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
