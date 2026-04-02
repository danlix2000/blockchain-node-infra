# =============================================================================
# OVH Storage Configurations
# =============================================================================
# Predefined partition layouts per server model. Used by install.tf for OS
# reinstallation. Based on OVH API install-settings for each model.
#
# All models use RAID-1 for OS disks with /boot (1GB) + / (remaining) + swap.
# Data disks are separate and handled by Ansible (RAID role or direct device).
# =============================================================================

locals {
  storage_configurations = {
    "scale-a1" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 2
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "scale-a2" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 2
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "scale-a3" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 2
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "scale-a4" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 2
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "adv-1" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 1
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "adv-2" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 2
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
    "adv-4" = {
      storage = [{
        disk_group_id = 1
        partitioning = {
          disks = 1
          layout = [
            { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = 1 },
            { file_system = "ext4", mount_point = "/", size = 0, raid_level = 1 },
            { file_system = "swap", mount_point = "swap", size = 512, raid_level = 1 },
          ]
        }
      }]
    }
  }

  # Per-node storage config: predefined models use fixed configs,
  # common_noswap uses per-node overrides for custom disk layouts.
  storage_for_node = {
    for k, v in var.nodes : k => (
      v.server_model == "common_noswap" ? {
        storage = [{
          disk_group_id = v.storage_disk_group_id
          partitioning = {
            disks = v.storage_os_disks_number
            layout = [
              { file_system = "ext4", mount_point = "/boot", size = 1024, raid_level = v.storage_os_disks_raid_level },
              { file_system = "ext4", mount_point = "/", size = 200000, raid_level = v.storage_os_disks_raid_level },
            ]
          }
        }]
      } : local.storage_configurations[v.server_model]
    )
  }
}
