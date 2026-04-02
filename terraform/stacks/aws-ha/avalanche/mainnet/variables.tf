# -----------------------------------------------------------------------------
# Project Configuration
# -----------------------------------------------------------------------------

variable "project_name" {
  type        = string
  description = "Project name prefix for all resources (must be unique per AWS account - used in IAM names)"
  default     = "avax-ha"
}

variable "chain" {
  type        = string
  description = "Blockchain chain name"
  default     = "avalanche"
}

variable "network" {
  type        = string
  description = "Network name (mainnet, fuji)"
  default     = "mainnet"
}

variable "platform" {
  type        = string
  description = "Cloud platform identifier for inventory naming"
  default     = "aws_ha"
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to all resources"
  default = {
    ManagedBy = "terraform"
  }
}

# -----------------------------------------------------------------------------
# Regional Configuration
# -----------------------------------------------------------------------------
# Each region defines its own VPC, nodes, and HAProxy instances.
# Provider aliases in versions.tf determine which AWS region to deploy to.
#
# AvalancheGo handles execution and consensus in a single process.
# P2P staking port 9651 is open for peer validator communication.

variable "regions" {
  type = map(object({
    # Network
    vpc_cidr             = string
    subnet_cidrs         = list(string)
    azs                  = list(string)
    allowed_ssh_cidrs    = optional(list(string), [])
    p2p_allowed_cidrs    = optional(list(string), ["0.0.0.0/0"])
    key_name             = string
    ssh_private_key_file = optional(string, "")

    # Backend AvalancheGo nodes (count-based - all nodes in pool are identical)
    node_count                  = optional(number, 2)
    node_type                   = optional(string, "full")
    node_instance_type          = string
    node_root_volume_size_gb    = optional(number, 50)
    node_data_volume_size_gb    = number
    node_data_volume_type       = optional(string, "gp3")
    node_data_volume_iops       = optional(number, 3000)
    node_data_volume_throughput = optional(number, 125)
    node_data_device_name       = optional(string, "/dev/sdf")
    node_associate_eip          = optional(bool, false)

    # HAProxy LB nodes (count-based)
    haproxy_count               = optional(number, 2)
    haproxy_instance_type       = string
    haproxy_root_volume_size_gb = optional(number, 30)
  }))
  description = "Per-region configuration. Key = AWS region name."
}

# -----------------------------------------------------------------------------
# DNS Configuration (Route 53)
# -----------------------------------------------------------------------------

variable "domain" {
  type        = string
  description = "FQDN for the HA RPC endpoint (e.g., rpc.avax.example.com)"
}

variable "route53_zone_id" {
  type        = string
  description = "Route 53 hosted zone ID"

  validation {
    condition     = can(regex("^Z[A-Z0-9]+$", var.route53_zone_id))
    error_message = "route53_zone_id must be a valid Route 53 hosted zone ID like Z0123456789ABCDEF."
  }
}
