variable "environment" {
  description = "Environment name, e.g. dev, staging, prod"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "westeurope"
}

variable "resource_group_name" {
  description = "Name of the resource group that contains the landing zone"
  type        = string
  default     = "rg-landingzone-dev"
}

variable "address_space" {
  description = "Address space for the landing zone VNet"
  type        = list(string)
  default     = ["10.20.0.0/16"]
}

variable "subnet_config" {
  description = "Map of subnet name to address prefix"
  type        = map(string)
  default = {
    app        = "10.20.1.0/24"
    data       = "10.20.2.0/24"
    management = "10.20.3.0/24"
  }
}

variable "landing_zone_operators" {
  description = "Object IDs of Entra ID principals granted the custom Landing Zone Operator role"
  type        = list(string)
  default     = []
}

variable "key_vault_secrets_readers" {
  description = "Object IDs of Entra ID principals granted Key Vault Secrets User"
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "Retention period in days for the Log Analytics workspace"
  type        = number
  default     = 90
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    project     = "secure-landing-zone"
    managed_by  = "terraform"
    environment = "dev"
  }
}
