-- Serverless SQL access plumbing, run once inside the medallion database.
-- Everything is guarded so the script is safe to re-run. Placeholders @@DFS@@
-- and @@MKPW@@ are substituted by scripts/run_sql.py from terraform outputs.

IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = '@@MKPW@@';
GO

-- The workspace managed identity is how serverless reaches the lake; no keys
-- or SAS tokens are stored anywhere.
IF NOT EXISTS (SELECT * FROM sys.database_scoped_credentials WHERE name = 'WorkspaceIdentity')
    CREATE DATABASE SCOPED CREDENTIAL [WorkspaceIdentity] WITH IDENTITY = 'Managed Identity';
GO

-- One data source at the account root; container names (bronze/silver/gold)
-- are just the leading path segment in each LOCATION below.
IF NOT EXISTS (SELECT * FROM sys.external_data_sources WHERE name = 'lake')
    CREATE EXTERNAL DATA SOURCE [lake]
    WITH (LOCATION = '@@DFS@@', CREDENTIAL = [WorkspaceIdentity]);
GO

IF NOT EXISTS (SELECT * FROM sys.external_file_formats WHERE name = 'ParquetFF')
    CREATE EXTERNAL FILE FORMAT [ParquetFF] WITH (FORMAT_TYPE = PARQUET);
GO
