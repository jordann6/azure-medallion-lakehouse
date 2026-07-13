-- Medallion transform, entirely in serverless SQL via CETAS.
-- bronze CSV (OPENROWSET) -> silver Parquet -> gold Parquet.
-- The demo empties the silver/gold folders before running, because CETAS
-- refuses to write into a non-empty LOCATION.

IF OBJECT_ID('dbo.gold_category_revenue') IS NOT NULL DROP EXTERNAL TABLE dbo.gold_category_revenue;
GO
IF OBJECT_ID('dbo.silver_orders') IS NOT NULL DROP EXTERNAL TABLE dbo.silver_orders;
GO

-- SILVER: type and clean the raw CSV, drop non-positive quantity/price, and
-- materialize a computed line_total as Parquet in the silver zone.
CREATE EXTERNAL TABLE dbo.silver_orders
WITH (LOCATION = 'silver/orders/', DATA_SOURCE = [lake], FILE_FORMAT = [ParquetFF])
AS
SELECT
    r.order_id,
    r.customer_id,
    CAST(r.order_date AS DATE)                         AS order_date,
    LOWER(r.product_category)                          AS product_category,
    UPPER(r.country)                                   AS country,
    r.quantity,
    r.unit_price,
    CAST(ROUND(r.quantity * r.unit_price, 2) AS DECIMAL(12, 2)) AS line_total
FROM OPENROWSET(
    BULK 'bronze/orders/orders.csv',
    DATA_SOURCE = 'lake',
    FORMAT = 'CSV',
    PARSER_VERSION = '2.0',
    HEADER_ROW = TRUE
) WITH (
    order_id         BIGINT        1,
    customer_id      BIGINT        2,
    order_date       VARCHAR(10)   3,
    product_category VARCHAR(50)   4,
    quantity         INT           5,
    unit_price       FLOAT         6,
    country          VARCHAR(4)    7
) AS r
WHERE r.quantity > 0 AND r.unit_price > 0;
GO

-- GOLD: revenue and order counts by category and country, read from the
-- silver Parquet, written back as Parquet in the gold zone.
CREATE EXTERNAL TABLE dbo.gold_category_revenue
WITH (LOCATION = 'gold/category_revenue/', DATA_SOURCE = [lake], FILE_FORMAT = [ParquetFF])
AS
SELECT
    product_category,
    country,
    COUNT_BIG(*)                            AS order_count,
    SUM(CAST(quantity AS BIGINT))           AS units_sold,
    CAST(SUM(line_total) AS DECIMAL(18, 2)) AS revenue
FROM dbo.silver_orders
GROUP BY product_category, country;
GO
