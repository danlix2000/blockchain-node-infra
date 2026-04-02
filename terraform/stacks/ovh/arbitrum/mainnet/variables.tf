# -----------------------------------------------------------------------------
# OVH Configuration
# -----------------------------------------------------------------------------

variable "ssh_public_key" {
  type        = string
  description = "SSH public key for server access (Ansible provisioning key)"
}

variable "chain" {
  type        = string
  description = "Blockchain chain name (ethereum, avalanche, arbitrum, etc.)"
  default     = "arbitrum"
}

variable "network" {
  type        = string
  description = "Network name (mainnet, sepolia, etc.)"
  default     = "mainnet"
}

variable "platform" {
  type        = string
  description = "Cloud platform (aws, latitude, ovh, etc.)"
  default     = "ovh"
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to all resources"
  default = {
    ManagedBy = "terraform"
  }
}

# -----------------------------------------------------------------------------
# DNS Configuration (Route 53) - Optional
# -----------------------------------------------------------------------------

variable "route53_zone_id" {
  type        = string
  description = "Route 53 hosted zone ID for DNS A records. Optional - if set, creates A records for nodes with a domain."
  default     = ""

  validation {
    condition     = var.route53_zone_id == "" || can(regex("^Z[A-Z0-9]+$", var.route53_zone_id))
    error_message = "route53_zone_id must be a valid Route 53 hosted zone ID like Z0123456789ABCDEF."
  }
}

# -----------------------------------------------------------------------------
# Node Configuration
# -----------------------------------------------------------------------------
# Pre-ordered OVH dedicated servers.
# Order servers on OVH console first, then import via service_name.
#
# Arbitrum mainnet node keys:
#   - classic: Classic archive (pre-Nitro, FROZEN image, ~700 GB)
#   - archive: Nitro archive (post-Nitro, ~37 TB)
#   - full:    Nitro full (pruned, ~2.1 TB)
# -----------------------------------------------------------------------------

variable "nodes" {
  type = map(object({
    role                 = optional(string)
    node_type            = optional(string)
    execution_client     = optional(string)
    consensus_client     = optional(string)
    service_name         = string
    server_model         = string
    site                 = optional(string, "")
    os_template          = optional(string, "ubuntu2404-server_64")
    skip_reinstall       = optional(bool, true)
    domain               = optional(string, "")
    data_device          = optional(string, "")
    classic_redirect_url = optional(string, "")
  }))
  description = "Pre-ordered OVH dedicated servers. Key = node name"
  default     = {}
}
