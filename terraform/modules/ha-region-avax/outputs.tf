output "haproxy_endpoints" {
  description = "Map of HAProxy endpoints for DNS module. Key = unique ID, value = { ip, region }."
  value = {
    for k, inst in module.compute_haproxy.instances : "${var.region_slug}-${k}" => {
      ip     = inst.eip_public_ip
      region = var.region
    }
  }
}

output "backend_instances" {
  description = "Map of backend AvalancheGo node instances"
  value       = module.compute.instances
}

output "haproxy_instances" {
  description = "Map of HAProxy LB instances"
  value       = module.compute_haproxy.instances
}

output "vpc_id" {
  description = "VPC ID for this region"
  value       = module.network.vpc_id
}
