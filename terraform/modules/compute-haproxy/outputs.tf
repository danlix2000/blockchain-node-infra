output "instances" {
  description = "Map of HAProxy instance details keyed by node name"
  value = {
    for k, inst in aws_instance.haproxy : k => {
      instance_id       = inst.id
      name              = inst.tags["Name"]
      public_ip         = inst.public_ip
      eip_public_ip     = aws_eip.haproxy[k].public_ip
      private_ip        = inst.private_ip
      availability_zone = inst.availability_zone
    }
  }
}
