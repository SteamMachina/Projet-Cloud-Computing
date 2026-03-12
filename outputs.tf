output "public_ip" {
  description = "Public IP of the VM"
  value       = azurerm_public_ip.example.ip_address
}

output "flask_url" {
  description = "Flask API base URL"
  value       = "http://${azurerm_public_ip.example.ip_address}:5000"
}

output "flask_files_url" {
  description = "Flask API files endpoint"
  value       = "http://${azurerm_public_ip.example.ip_address}:5000/files"
}

output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.example.name
}

output "storage_blob_endpoint" {
  description = "Blob storage endpoint"
  value       = azurerm_storage_account.example.primary_blob_endpoint
}

output "ssh_command" {
  description = "SSH command to connect to the VM"
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.example.ip_address}"
}
