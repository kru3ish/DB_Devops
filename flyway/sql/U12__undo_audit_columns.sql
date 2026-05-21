-- U12 Undo audit columns
DROP TRIGGER IF EXISTS trig_fw_orders_updated_at ON fw_orders;
DROP TRIGGER IF EXISTS trig_fw_products_updated_at ON fw_products;
DROP TRIGGER IF EXISTS trig_fw_customers_updated_at ON fw_customers;
DROP FUNCTION IF EXISTS fw_update_updated_at();
ALTER TABLE fw_orders DROP COLUMN IF EXISTS updated_at;
ALTER TABLE fw_products DROP COLUMN IF EXISTS updated_at;
ALTER TABLE fw_customers DROP COLUMN IF EXISTS updated_at;
