# -----------------------------------------------------------------------------
# Latitude Configuration
# -----------------------------------------------------------------------------

variable "project_id" {
  type        = string
  description = "Latitude.sh project ID (from dashboard)"
}

variable "project_name" {
  type        = string
  description = "Latitude.sh project name (from dashboard: Projects)"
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
  default     = "latitude"
}

variable "ssh_key_ids" {
  type        = list(string)
  description = "Latitude.sh SSH key IDs (from dashboard: Account > SSH Keys)"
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
# Pre-ordered Latitude.sh bare metal servers.
# Order servers on dashboard first, then import via latitude_id.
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
    latitude_id          = string
    latitude_label       = string
    plan                 = string
    site                 = string
    operating_system     = optional(string, "ubuntu_24_04_x64_lts")
    billing              = optional(string, "hourly")
    raid                 = optional(string)
    domain               = optional(string, "")
    data_device          = optional(string, "/dev/md127")
    classic_redirect_url = optional(string, "")
  }))
  description = "Pre-ordered Latitude.sh bare metal servers. Key = node name"
  default     = {}
}
