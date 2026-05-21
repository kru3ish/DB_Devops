-- V12 Add shipping table (SQL Server)

CREATE TABLE fw_shipping (
    id INT IDENTITY(1,1) PRIMARY KEY,
    order_id INT NOT NULL,
    address VARCHAR(500) NOT NULL,
    city VARCHAR(100) NOT NULL,
    state VARCHAR(50),
    zip_code VARCHAR(20),
    shipped_at DATETIME2,
    CONSTRAINT FK_fw_shipping_order FOREIGN KEY (order_id) REFERENCES fw_orders(id)
);
