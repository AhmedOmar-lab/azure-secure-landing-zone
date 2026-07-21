variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "environment" {
  type = string
}

variable "log_retention_days" {
  type = number
}

variable "vnet_id" {
  type = string
}

variable "nsg_ids" {
  type = map(string)
}

variable "key_vault_id" {
  type = string
}

variable "tags" {
  type = map(string)
}
