output "resource_group" {
  value = azurerm_resource_group.rg.name
}

output "storage_account" {
  value = azurerm_storage_account.lake.name
}

output "serverless_sql_endpoint" {
  description = "Synapse serverless (on-demand) SQL endpoint."
  value       = azurerm_synapse_workspace.ws.connectivity_endpoints["sqlOnDemand"]
}

output "sql_admin_login" {
  value = azurerm_synapse_workspace.ws.sql_administrator_login
}

output "sql_admin_password" {
  value     = random_password.sql_admin.result
  sensitive = true
}

output "storage_dfs_url" {
  description = "ADLS Gen2 dfs endpoint used by the external data source."
  value       = "https://${azurerm_storage_account.lake.name}.dfs.core.windows.net"
}
