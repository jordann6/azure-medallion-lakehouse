-- Read the gold Parquet: top category/country pairs by revenue.
SELECT TOP 10
    product_category,
    country,
    order_count,
    revenue
FROM dbo.gold_category_revenue
ORDER BY revenue DESC;
GO
