-- V12 Add audit columns (SQL Server)
ALTER TABLE fw_customers ADD updated_at DATETIME2;
ALTER TABLE fw_products ADD updated_at DATETIME2;
ALTER TABLE fw_orders ADD updated_at DATETIME2;
GO

CREATE OR ALTER TRIGGER trig_fw_customers_updated_at ON fw_customers
AFTER UPDATE AS
BEGIN
    UPDATE fw_customers SET updated_at = GETDATE()
    FROM fw_customers c INNER JOIN inserted i ON c.id = i.id;
END;
GO

CREATE OR ALTER TRIGGER trig_fw_products_updated_at ON fw_products
AFTER UPDATE AS
BEGIN
    UPDATE fw_products SET updated_at = GETDATE()
    FROM fw_products p INNER JOIN inserted i ON p.id = i.id;
END;
GO

CREATE OR ALTER TRIGGER trig_fw_orders_updated_at ON fw_orders
AFTER UPDATE AS
BEGIN
    UPDATE fw_orders SET updated_at = GETDATE()
    FROM fw_orders o INNER JOIN inserted i ON o.id = i.id;
END;
GO
