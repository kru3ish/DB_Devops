-- V13 Hotfix: Add shipping address to orders (SQL Server)
ALTER TABLE fw_orders ADD shipping_address VARCHAR(MAX);
ALTER TABLE fw_orders ADD shipping_city VARCHAR(100);
ALTER TABLE fw_orders ADD shipping_zip VARCHAR(20);
