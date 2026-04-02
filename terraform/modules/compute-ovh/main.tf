# =============================================================================
# OVH Dedicated Servers
# =============================================================================
# Servers are pre-ordered via the OVH console, then imported into Terraform
# state using the service_name field from each node definition.
#
# Workflow:
#   1. Order servers on OVH console (Bare Metal Cloud > Dedicated Servers)
#   2. Note the service name (nsXXXXXXX.ip-XX-XX-XX.net) from dashboard
#   3. Run: terraform init && terraform apply -var-file=nodes.tfvars
#      (Terraform imports existing servers and creates Ansible inventory)
#
# Authentication (environment variables):
#   export OVH_ENDPOINT="ovh-us"
#   export OVH_APPLICATION_KEY="xxx"
#   export OVH_APPLICATION_SECRET="xxx"
#   export OVH_CONSUMER_KEY="xxx"
#
# Create credentials at: https://api.ovh.com/createToken/
# =============================================================================

resource "ovh_dedicated_server" "node" {
  for_each = var.nodes

  service_name   = each.value.service_name
  display_name   = each.value.name
  rescue_ssh_key = var.ssh_public_key

  keep_service_after_destroy = true
}
