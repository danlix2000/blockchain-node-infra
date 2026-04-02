output "servers" {
  description = "Map of server details keyed by node name"
  value = {
    for k, srv in ovh_dedicated_server.node : k => {
      server_id    = srv.server_id
      name         = var.nodes[k].name
      ip           = srv.ip
      service_name = srv.service_name
      site         = var.nodes[k].site
      server_model = var.nodes[k].server_model
      data_device  = var.nodes[k].data_device
    }
  }
}

output "server_ips" {
  description = "Map of server IPs keyed by node name"
  value       = { for k, srv in ovh_dedicated_server.node : k => srv.ip }
}
