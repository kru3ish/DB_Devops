-- This migration intentionally violates governance policies (for testing)
-- It should be BLOCKED by the "Prevent DROP TABLE" policy

DROP TABLE IF EXISTS fw_customers;

-- This should be blocked by "Restrict Bulk Data Operations" (DELETE without WHERE)
DELETE FROM fw_orders;

-- This should be blocked by "Prevent Dangerous Operations"
ALTER SYSTEM SET max_connections = 1000;
