-- V11 Add indexes (SQL Server)

CREATE INDEX idx_fw_orders_customer ON fw_orders(customer_id);
CREATE INDEX idx_fw_orders_status ON fw_orders(status);
CREATE INDEX idx_fw_order_items_order ON fw_order_items(order_id);
CREATE INDEX idx_fw_order_items_product ON fw_order_items(product_id);
