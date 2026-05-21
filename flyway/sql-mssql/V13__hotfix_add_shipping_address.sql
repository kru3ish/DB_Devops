-- V13 Hotfix: add shipping address to orders (SQL Server)

ALTER TABLE fw_orders ADD shipping_address VARCHAR(500);
