-- V11 Performance Indexes (SQL Server)
CREATE INDEX idx_fw_customers_email ON fw_customers(email);
CREATE INDEX idx_fw_orders_customer_id ON fw_orders(customer_id);
CREATE INDEX idx_fw_orders_status ON fw_orders(status);
CREATE INDEX idx_fw_order_items_order_id ON fw_order_items(order_id);
CREATE INDEX idx_fw_order_items_product_id ON fw_order_items(product_id);
