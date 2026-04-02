# =============================================================================
# OVH Dedicated Server OS Installation
# =============================================================================
# Triggers OS (re)install on pre-ordered servers. Only runs for nodes where
# skip_reinstall = false. Storage configuration is per server model.
#
# WARNING: This is a destructive operation. It wipes the server and
# reinstalls the OS. Set skip_reinstall = true for existing servers.
# =============================================================================

resource "ovh_dedicated_server_reinstall_task" "install" {
  for_each = { for k, v in var.nodes : k => v if !v.skip_reinstall }

  service_name = each.value.service_name
  os           = each.value.os_template

  storage {
    disk_group_id = local.storage_for_node[each.key].storage[0].disk_group_id

    partitioning {
      disks = local.storage_for_node[each.key].storage[0].partitioning.disks

      dynamic "layout" {
        for_each = local.storage_for_node[each.key].storage[0].partitioning.layout
        content {
          file_system = layout.value.file_system
          mount_point = layout.value.mount_point
          size        = layout.value.size
          raid_level  = layout.value.raid_level
        }
      }
    }
  }

  customizations {
    hostname = each.value.name
    ssh_key  = var.ssh_public_key
  }
}
