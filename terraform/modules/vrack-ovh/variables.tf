variable "vrack_name" {
  type        = string
  description = "Name and description for the vRack"
}

variable "server_service_names" {
  type        = list(string)
  description = "OVH dedicated server service names to attach to the vRack"
}

variable "additional_ips" {
  type        = list(string)
  description = "Additional IP CIDRs to attach to the vRack"
  default     = []
}
