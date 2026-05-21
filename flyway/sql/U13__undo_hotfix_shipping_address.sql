-- U13 Undo shipping address hotfix
ALTER TABLE fw_orders DROP COLUMN IF EXISTS shipping_zip;
ALTER TABLE fw_orders DROP COLUMN IF EXISTS shipping_city;
ALTER TABLE fw_orders DROP COLUMN IF EXISTS shipping_address;
