-- This migration follows all governance policies (compliant example)

CREATE TABLE fw_audit_log (
    id SERIAL PRIMARY KEY,
    action VARCHAR(50) NOT NULL,
    table_name VARCHAR(100) NOT NULL,
    record_id INTEGER,
    changed_by VARCHAR(100),
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    old_values JSONB,
    new_values JSONB
);

CREATE INDEX idx_fw_audit_log_table ON fw_audit_log(table_name);
CREATE INDEX idx_fw_audit_log_date ON fw_audit_log(changed_at);

-- Safe DELETE with WHERE clause
DELETE FROM fw_orders WHERE status = 'cancelled' AND created_at < NOW() - INTERVAL '90 days';
