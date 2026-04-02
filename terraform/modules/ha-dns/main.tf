# -----------------------------------------------------------------------------
# Route 53 Health Checks (per HAProxy endpoint)
# -----------------------------------------------------------------------------
# One health check per HAProxy IP. Checks HTTPS :443 /health.
# Returns healthy when HAProxy reports at least one backend is up.

resource "aws_route53_health_check" "haproxy" {
  for_each = var.endpoints

  ip_address        = each.value.ip
  port              = 443
  type              = "HTTPS"
  resource_path     = var.health_check_path
  request_interval  = var.health_check_interval
  failure_threshold = 3

  tags = merge(var.tags, {
    Name = "haproxy-${each.key}"
  })
}

# -----------------------------------------------------------------------------
# Calculated Health Checks (per region)
# -----------------------------------------------------------------------------
# Healthy if ANY HAProxy in the region is healthy (OR logic).
# Attached to the latency record so Route 53 fails over to another
# region only when ALL HAProxies in this region are down.

locals {
  # Group endpoints by region: { "us-east-1" = ["us_east_1-haproxy-1", ...] }
  endpoints_by_region = {
    for k, v in var.endpoints : v.region => k...
  }
}

resource "aws_route53_health_check" "region" {
  for_each = local.endpoints_by_region

  type                   = "CALCULATED"
  child_health_threshold = 1 # Healthy if at least 1 child is healthy

  child_healthchecks = [
    for ep_key in each.value : aws_route53_health_check.haproxy[ep_key].id
  ]

  tags = merge(var.tags, {
    Name = "region-${each.key}"
  })
}

# -----------------------------------------------------------------------------
# Route 53 Latency-Based Routing Records (per region)
# -----------------------------------------------------------------------------
# One A record per region with all HAProxy IPs in that region.
# Route 53 allows only one latency record per region for the same name+type.
# Route 53 returns the nearest healthy region to the client.

resource "aws_route53_record" "haproxy" {
  for_each = local.endpoints_by_region

  zone_id = var.route53_zone_id
  name    = var.domain
  type    = "A"
  ttl     = var.record_ttl

  latency_routing_policy {
    region = each.key
  }

  set_identifier  = each.key
  health_check_id = aws_route53_health_check.region[each.key].id
  records         = [for ep_key in each.value : var.endpoints[ep_key].ip]
}
