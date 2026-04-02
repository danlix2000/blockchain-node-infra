variable "domain" {
  type        = string
  description = "FQDN for the HA RPC endpoint (e.g., rpc.eth.example.com)"
}

variable "route53_zone_id" {
  type        = string
  description = "Route 53 hosted zone ID"

  validation {
    condition     = can(regex("^Z[A-Z0-9]+$", var.route53_zone_id))
    error_message = "route53_zone_id must be a valid Route 53 hosted zone ID like Z0123456789ABCDEF."
  }
}

variable "endpoints" {
  type = map(object({
    ip     = string
    region = string
  }))
  description = "Map of HAProxy endpoints. Key = unique identifier, value = { ip, region }."
}

variable "health_check_path" {
  type        = string
  description = "Path for HTTPS health check"
  default     = "/health"
}

variable "health_check_interval" {
  type        = number
  description = "Health check interval in seconds (10 or 30)"
  default     = 30

  validation {
    condition     = contains([10, 30], var.health_check_interval)
    error_message = "health_check_interval must be 10 or 30 (Route 53 only accepts these values)."
  }
}

variable "record_ttl" {
  type        = number
  description = "TTL for DNS records in seconds"
  default     = 60
}

variable "tags" {
  type        = map(string)
  description = "Global tags"
  default     = {}
}
