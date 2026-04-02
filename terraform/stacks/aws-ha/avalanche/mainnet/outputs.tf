# -----------------------------------------------------------------------------
# Regional Outputs
# -----------------------------------------------------------------------------

output "us_east_1_vpc_id" {
  description = "VPC ID in us-east-1"
  value       = module.us_east_1.vpc_id
}

output "eu_west_1_vpc_id" {
  description = "VPC ID in eu-west-1"
  value       = module.eu_west_1.vpc_id
}

output "us_east_1_backend_instances" {
  description = "Backend AvalancheGo node instances in us-east-1"
  value       = module.us_east_1.backend_instances
}

output "eu_west_1_backend_instances" {
  description = "Backend AvalancheGo node instances in eu-west-1"
  value       = module.eu_west_1.backend_instances
}

output "us_east_1_haproxy_instances" {
  description = "HAProxy LB instances in us-east-1"
  value       = module.us_east_1.haproxy_instances
}

output "eu_west_1_haproxy_instances" {
  description = "HAProxy LB instances in eu-west-1"
  value       = module.eu_west_1.haproxy_instances
}

# -----------------------------------------------------------------------------
# DNS Outputs
# -----------------------------------------------------------------------------

output "ha_dns_fqdn" {
  description = "HA RPC endpoint FQDN"
  value       = module.dns.fqdn
}

output "ha_dns_health_check_ids" {
  description = "Route 53 health check IDs per HAProxy endpoint"
  value       = module.dns.health_check_ids
}

# -----------------------------------------------------------------------------
# Ansible Outputs
# -----------------------------------------------------------------------------

output "ansible_inventory_file" {
  description = "Path to generated Ansible inventory file"
  value       = local_file.ansible_inventory.filename
}
