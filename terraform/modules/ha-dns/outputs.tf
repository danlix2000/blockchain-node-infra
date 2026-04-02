output "health_check_ids" {
  description = "Map of per-endpoint health check IDs"
  value = {
    for k, hc in aws_route53_health_check.haproxy : k => hc.id
  }
}

output "region_health_check_ids" {
  description = "Map of per-region calculated health check IDs"
  value = {
    for k, hc in aws_route53_health_check.region : k => hc.id
  }
}

output "fqdn" {
  description = "The FQDN of the HA DNS record"
  value       = var.domain
}
