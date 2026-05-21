-- V13 Hotfix: Add shipping address to orders
ALTER TABLE fw_orders ADD COLUMN IF NOT EXISTS shipping_address TEXT;
ALTER TABLE fw_orders ADD COLUMN IF NOT EXISTS shipping_city VARCHAR(100);
ALTER TABLE fw_orders ADD COLUMN IF NOT EXISTS shipping_zip VARCHAR(20);
