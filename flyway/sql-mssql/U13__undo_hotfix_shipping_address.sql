-- U13 Undo shipping address hotfix (SQL Server)
ALTER TABLE fw_orders DROP COLUMN shipping_zip;
ALTER TABLE fw_orders DROP COLUMN shipping_city;
ALTER TABLE fw_orders DROP COLUMN shipping_address;
