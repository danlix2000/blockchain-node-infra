# -----------------------------------------------------------------------------
# Compute Outputs
# -----------------------------------------------------------------------------

output "server_info" {
  description = "Bare metal server details"
  value       = module.compute.servers
}

output "server_ips" {
  description = "Server IPs"
  value       = module.compute.server_ips
}

# -----------------------------------------------------------------------------
# Ansible Outputs
# -----------------------------------------------------------------------------

output "ansible_inventory_file" {
  description = "Path to generated Ansible inventory file"
  value       = local_file.ansible_inventory.filename
}
