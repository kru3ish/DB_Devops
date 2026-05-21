-- V10 Initial Schema for Flyway (SQL Server)

CREATE TABLE fw_customers (
    id INT IDENTITY(1,1) PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    created_at DATETIME2 DEFAULT GETDATE()
);

CREATE TABLE fw_products (
    id INT IDENTITY(1,1) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    stock INT DEFAULT 0,
    created_at DATETIME2 DEFAULT GETDATE()
);

CREATE TABLE fw_orders (
    id INT IDENTITY(1,1) PRIMARY KEY,
    customer_id INT NOT NULL,
    order_date DATETIME2 DEFAULT GETDATE(),
    status VARCHAR(50) DEFAULT 'PENDING',
    CONSTRAINT FK_fw_orders_customer FOREIGN KEY (customer_id) REFERENCES fw_customers(id)
);

CREATE TABLE fw_order_items (
    id INT IDENTITY(1,1) PRIMARY KEY,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    CONSTRAINT FK_fw_order_items_order FOREIGN KEY (order_id) REFERENCES fw_orders(id),
    CONSTRAINT FK_fw_order_items_product FOREIGN KEY (product_id) REFERENCES fw_products(id)
);
