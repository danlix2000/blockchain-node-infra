data "ovh_me" "account" {}

data "ovh_dedicated_server" "servers" {
  for_each     = toset(var.server_service_names)
  service_name = each.key
}

data "ovh_order_cart" "cart" {
  ovh_subsidiary = data.ovh_me.account.ovh_subsidiary
}

data "ovh_order_cart_product_plan" "vrack" {
  cart_id        = data.ovh_order_cart.cart.id
  price_capacity = "renew"
  product        = "vrack"
  plan_code      = "vrack"
}
