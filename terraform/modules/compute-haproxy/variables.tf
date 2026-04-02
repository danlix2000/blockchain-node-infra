variable "project_name" {
  type        = string
  description = "Project name prefix"
}

variable "key_name" {
  type        = string
  description = "EC2 key pair name"
}

variable "vpc_security_group_ids" {
  type        = map(list(string))
  description = "Security group IDs per node (key = node key from var.haproxy_nodes)"
}

variable "haproxy_nodes" {
  type = map(object({
    name                = string
    instance_type       = string
    root_volume_size_gb = number
    subnet_id           = string
  }))

  description = "HAProxy node definitions. Key = hostname."
}

variable "route53_zone_id" {
  type        = string
  description = "Route 53 hosted zone ID. Used to scope Certbot IAM permissions."
  default     = ""
}

variable "tags" {
  type        = map(string)
  description = "Global tags"
  default     = {}
}
