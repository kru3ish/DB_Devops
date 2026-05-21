-- U12 Undo audit columns (SQL Server)
DROP TRIGGER IF EXISTS trig_fw_orders_updated_at;
DROP TRIGGER IF EXISTS trig_fw_products_updated_at;
DROP TRIGGER IF EXISTS trig_fw_customers_updated_at;
ALTER TABLE fw_orders DROP COLUMN updated_at;
ALTER TABLE fw_products DROP COLUMN updated_at;
ALTER TABLE fw_customers DROP COLUMN updated_at;
