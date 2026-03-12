variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
  sensitive   = true
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "francecentral"
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
  default     = "example-resources"
}

variable "vm_size" {
  description = "Size of the virtual machine"
  type        = string
  default     = "Standard_B2s_v2"
}

variable "admin_username" {
  description = "VM admin username"
  type        = string
  default     = "testadmin"
}

variable "admin_password" {
  description = "VM admin password"
  type        = string
  sensitive   = true
}

variable "storage_account_name" {
  description = "Globally unique storage account name"
  type        = string
}

variable "container_name" {
  description = "Blob storage container name"
  type        = string
  default     = "content"
}
