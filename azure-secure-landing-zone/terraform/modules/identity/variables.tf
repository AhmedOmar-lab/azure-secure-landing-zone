variable "resource_group_id" {
  type = string
}

variable "subscription_id_scope" {
  type = string
}

variable "landing_zone_operators" {
  type    = list(string)
  default = []
}
