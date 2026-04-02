# -----------------------------------------------------------------------------
# Region Identity
# -----------------------------------------------------------------------------

variable "region" {
  type        = string
  description = "AWS region for this HA region module (e.g., us-east-1)"
}

variable "region_slug" {
  type        = string
  description = "Region slug for Ansible groups (e.g., us_east_1). Used in backend_<slug> and region_<slug> groups."
}

# -----------------------------------------------------------------------------
# Project / Chain
# -----------------------------------------------------------------------------

variable "project_name" {
  type        = string
  description = "Project name prefix for all resources"
}

variable "chain" {
  type        = string
  description = "Blockchain chain name"
  default     = "arbitrum"
}

variable "network" {
  type        = string
  description = "Network name (mainnet, sepolia)"
}

variable "tags" {
  type        = map(string)
  description = "Global tags"
  default     = {}
}

# -----------------------------------------------------------------------------
# Network Configuration
# -----------------------------------------------------------------------------

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR block"
}

variable "subnet_cidrs" {
  type        = list(string)
  description = "Subnet CIDR blocks"
}

variable "azs" {
  type        = list(string)
  description = "Availability zones (1:1 with subnet_cidrs)"
}

variable "allowed_ssh_cidrs" {
  type        = list(string)
  description = "Allowed CIDRs for SSH"
  default     = []
}

variable "p2p_allowed_cidrs" {
  type        = list(string)
  description = "Allowed CIDRs for P2P ports (not used by Arbitrum L2 but kept for interface consistency)"
  default     = ["0.0.0.0/0"]
}

# -----------------------------------------------------------------------------
# Compute Configuration
# -----------------------------------------------------------------------------

variable "key_name" {
  type        = string
  description = "EC2 key pair name"
}

variable "ssh_private_key_file" {
  type        = string
  description = "Path to SSH private key for Ansible (e.g., ~/.ssh/my-key.pem)"
  default     = ""
}

variable "route53_zone_id" {
  type        = string
  description = "Route 53 hosted zone ID for Certbot IAM scoping"
  default     = ""
}

variable "domain" {
  type        = string
  description = "FQDN for HAProxy TLS cert (e.g., rpc.arb.example.com). Passed to Ansible as haproxy_domain."
  default     = ""
}

# -----------------------------------------------------------------------------
# Backend Arbitrum Nodes (count-based)
# -----------------------------------------------------------------------------
# All nodes in an HA pool are identical. Specify count + spec;
# the module generates node-1, node-2, ... with round-robin subnet placement.
#
# Arbitrum is an L2 and syncs from the sequencer feed - no inbound P2P ports
# are required. Both Nitro full and archive nodes use the same Docker image.

variable "node_count" {
  type        = number
  description = "Number of backend Arbitrum Nitro nodes to deploy"
  default     = 2
}

variable "node_type" {
  type        = string
  description = "Node type: full (pruned, snapshot init) or archive (full history)"
  default     = "full"
}

variable "node_instance_type" {
  type        = string
  description = "EC2 instance type for backend nodes"
}

variable "node_root_volume_size_gb" {
  type        = number
  description = "Root EBS volume size in GB for backend nodes"
  default     = 50
}

variable "node_data_volume_size_gb" {
  type        = number
  description = "Data EBS volume size in GB for backend nodes"
}

variable "node_data_volume_type" {
  type        = string
  description = "Data EBS volume type for backend nodes"
  default     = "gp3"
}

variable "node_data_volume_iops" {
  type        = number
  description = "Data EBS volume IOPS for backend nodes"
  default     = 3000
}

variable "node_data_volume_throughput" {
  type        = number
  description = "Data EBS volume throughput (MB/s) for backend nodes"
  default     = 125
}

variable "node_data_device_name" {
  type        = string
  description = "Data EBS device name for backend nodes"
  default     = "/dev/sdf"
}

variable "node_associate_eip" {
  type        = bool
  description = "Associate Elastic IP with backend nodes"
  default     = false
}

# -----------------------------------------------------------------------------
# HAProxy LB Nodes (count-based)
# -----------------------------------------------------------------------------

variable "haproxy_count" {
  type        = number
  description = "Number of HAProxy LB nodes to deploy"
  default     = 2
}

variable "haproxy_instance_type" {
  type        = string
  description = "EC2 instance type for HAProxy nodes"
}

variable "haproxy_root_volume_size_gb" {
  type        = number
  description = "Root EBS volume size in GB for HAProxy nodes"
  default     = 30
}
