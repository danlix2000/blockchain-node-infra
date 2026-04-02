variable "ssh_public_key" {
  type        = string
  description = "SSH public key for server access (Ansible provisioning key)"
}

variable "nodes" {
  type = map(object({
    name             = string
    role             = string
    node_type        = optional(string, "full")
    execution_client = optional(string, "reth")
    consensus_client = optional(string, "lighthouse")
    service_name     = string
    server_model     = string
    site             = optional(string, "")
    os_template      = optional(string, "ubuntu2404-server_64")
    skip_reinstall   = optional(bool, true)
    data_device      = optional(string, "")

    # Storage overrides for common_noswap model only
    storage_disk_group_id       = optional(number, 1)
    storage_os_disks_number     = optional(number, 2)
    storage_os_disks_raid_level = optional(number, 1)
  }))

  description = "Pre-ordered OVH dedicated servers to import and manage"
  default     = {}

  validation {
    condition = alltrue([
      for k, v in var.nodes : contains([
        "scale-a1", "scale-a2", "scale-a3", "scale-a4",
        "adv-1", "adv-2", "adv-4", "common_noswap"
      ], v.server_model)
    ])
    error_message = "Unsupported server_model. Supported: scale-a1, scale-a2, scale-a3, scale-a4, adv-1, adv-2, adv-4, common_noswap."
  }
}

variable "tags" {
  type        = map(string)
  description = "Global tags"
  default     = {}
}
