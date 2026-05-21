-- V12 Add audit columns
ALTER TABLE fw_customers ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP;
ALTER TABLE fw_products ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP;
ALTER TABLE fw_orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP;

CREATE OR REPLACE FUNCTION fw_update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trig_fw_customers_updated_at ON fw_customers;
CREATE TRIGGER trig_fw_customers_updated_at BEFORE UPDATE ON fw_customers
    FOR EACH ROW EXECUTE FUNCTION fw_update_updated_at();

DROP TRIGGER IF EXISTS trig_fw_products_updated_at ON fw_products;
CREATE TRIGGER trig_fw_products_updated_at BEFORE UPDATE ON fw_products
    FOR EACH ROW EXECUTE FUNCTION fw_update_updated_at();

DROP TRIGGER IF EXISTS trig_fw_orders_updated_at ON fw_orders;
CREATE TRIGGER trig_fw_orders_updated_at BEFORE UPDATE ON fw_orders
    FOR EACH ROW EXECUTE FUNCTION fw_update_updated_at();
