data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  lower   = true
  upper   = false
  numeric = true
  special = false
}

resource "random_password" "sql_admin" {
  length           = 24
  special          = true
  override_special = "_%@"
}

locals {
  suffix       = random_string.suffix.result
  storage_name = "${var.name_prefix}${local.suffix}" # 3-24 lowercase alnum
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-${var.name_prefix}-${local.suffix}"
  location = var.location
}

# ADLS Gen2: a Standard LRS account with the hierarchical namespace on, which
# is what turns Blob storage into a real data lake with directory semantics.
resource "azurerm_storage_account" "lake" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = azurerm_resource_group.rg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true

  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
}

# The medallion zones. bronze holds raw CSV as ingested; silver and gold hold
# the Parquet that Synapse CETAS writes. synapsefs is the workspace's own
# default filesystem, kept separate from the data zones.
resource "azurerm_storage_data_lake_gen2_filesystem" "bronze" {
  name               = "bronze"
  storage_account_id = azurerm_storage_account.lake.id
}

resource "azurerm_storage_data_lake_gen2_filesystem" "silver" {
  name               = "silver"
  storage_account_id = azurerm_storage_account.lake.id
}

resource "azurerm_storage_data_lake_gen2_filesystem" "gold" {
  name               = "gold"
  storage_account_id = azurerm_storage_account.lake.id
}

resource "azurerm_storage_data_lake_gen2_filesystem" "synapsefs" {
  name               = "synapsefs"
  storage_account_id = azurerm_storage_account.lake.id
}

# Synapse workspace. We only ever use the built-in serverless SQL pool, which
# is free at rest and billed per TB scanned, so no dedicated pool is created.
resource "azurerm_synapse_workspace" "ws" {
  name                                 = "syn-${var.name_prefix}-${local.suffix}"
  resource_group_name                  = azurerm_resource_group.rg.name
  location                             = azurerm_resource_group.rg.location
  storage_data_lake_gen2_filesystem_id = azurerm_storage_data_lake_gen2_filesystem.synapsefs.id
  sql_administrator_login              = "sqladminuser"
  sql_administrator_login_password     = random_password.sql_admin.result

  identity {
    type = "SystemAssigned"
  }
}

# Let the client machine reach the serverless SQL endpoint.
resource "azurerm_synapse_firewall_rule" "client" {
  name                 = "client-ip"
  synapse_workspace_id = azurerm_synapse_workspace.ws.id
  start_ip_address     = var.client_ip
  end_ip_address       = var.client_ip
}

# Serverless SQL reads and writes the lake as the workspace managed identity
# (via the database-scoped credential in sql/01), so that identity needs data
# access on the storage account.
resource "azurerm_role_assignment" "synapse_blob" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_synapse_workspace.ws.identity[0].principal_id
}

# The deploying user uploads the bronze CSV with the data-plane API, so it also
# needs blob data access (control-plane owner is not enough for AAD data ops).
resource "azurerm_role_assignment" "deployer_blob" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
