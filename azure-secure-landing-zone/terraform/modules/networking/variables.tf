variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "environment" {
  type = string
}

variable "address_space" {
  type = list(string)
}

variable "subnet_config" {
  type = map(string)
}

variable "tags" {
  type = map(string)
}
