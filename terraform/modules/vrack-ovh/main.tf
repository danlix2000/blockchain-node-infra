# =============================================================================
# OVH vRack Private Networking
# =============================================================================
# Creates a vRack and attaches dedicated servers for Layer 2 private
# networking between OVH bare metal servers.
#
# Usage: Call this module separately or from a stack when private networking
# is needed between OVH servers.
# =============================================================================

# Create the vRack
resource "ovh_vrack" "vrack" {
  ovh_subsidiary = data.ovh_order_cart.cart.ovh_subsidiary
  name           = var.vrack_name
  description    = var.vrack_name

  plan {
    duration     = data.ovh_order_cart_product_plan.vrack.selected_price[0].duration
    plan_code    = data.ovh_order_cart_product_plan.vrack.plan_code
    pricing_mode = data.ovh_order_cart_product_plan.vrack.selected_price[0].pricing_mode
  }
}

# Attach dedicated servers to the vRack
resource "ovh_vrack_dedicated_server_interface" "server" {
  for_each = toset(var.server_service_names)

  service_name = ovh_vrack.vrack.id
  interface_id = try(
    data.ovh_dedicated_server.servers[each.key].enabled_vrack_vnis[0],
    data.ovh_dedicated_server.servers[each.key].enabled_vrack_aggregation_vnis[0]
  )

  depends_on = [ovh_vrack.vrack]
}

# Attach additional IP blocks to the vRack
resource "ovh_vrack_ip" "ip" {
  count = length(var.additional_ips)

  service_name = ovh_vrack.vrack.id
  block        = var.additional_ips[count.index]
}
