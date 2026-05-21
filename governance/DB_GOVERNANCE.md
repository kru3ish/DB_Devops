# DB Governance - Harness Database DevOps

## Overview

DB Governance in Harness uses **OPA (Open Policy Agent)** with **Rego** policies to enforce SQL-level rules on database migrations before they reach the database. This prevents destructive, non-compliant, or risky SQL from being executed.

---

## Architecture

```
Developer writes migration SQL
        │
        ▼
┌─────────────────────────────┐
│  Pipeline: Preview SQL Step  │  (DBSchemaUpdateSQL)
│  Generates pending SQL       │
└─────────────────────────────┘
        │
        ▼
┌─────────────────────────────┐
│  OPA Policy Evaluation       │  (Policy Set: db_devops_governance)
│  input.sqlStatements[]       │
│  input.dbInstance.type       │
└─────────────────────────────┘
        │
   ┌────┴────┐
   │         │
 PASS      FAIL
   │         │
   ▼         ▼
┌─────┐   ┌──────────┐
│Approve│  │ BLOCKED  │
│ Gate  │  │ (Error)  │
└─────┘   └──────────┘
   │
   ▼
┌─────────────────────────────┐
│  Pipeline: Apply Step        │  (DBSchemaApply)
│  Executes migration          │
└─────────────────────────────┘
```

---

## Policies Created

### 1. Prevent DROP TABLE (`prevent_drop_table`)
**Severity:** Error (blocks execution)

Blocks any SQL statement containing `DROP TABLE`. Tables should never be dropped in a migration — instead, use a planned deprecation process with backups.

**Blocked patterns:**
- `DROP TABLE users;`
- `DROP TABLE IF EXISTS fw_customers;`

---

### 2. Enforce Naming Conventions (`enforce_naming_conventions`)
**Severity:** Error (blocks execution)

Enforces:
- Table names must start with a lowercase letter or underscore (snake_case)
- `TRUNCATE TABLE` is blocked (use `DELETE FROM ... WHERE ...` instead)

**Blocked patterns:**
- `CREATE TABLE UserAccounts (...)` — uppercase not allowed
- `CREATE TABLE 1_bad_name (...)` — can't start with number
- `TRUNCATE TABLE fw_orders;`

---

### 3. Prevent Dangerous Operations (`prevent_dangerous_operations`)
**Severity:** Error (blocks execution)

Blocks:
- `DROP DATABASE` — catastrophic, never allowed in migrations
- `ALTER SYSTEM` — PostgreSQL config changes don't belong in migrations
- Direct writes to `pg_*` system catalogs
- `GRANT/REVOKE SUPERUSER` — privilege escalation

**Blocked patterns:**
- `DROP DATABASE pgdbdevops;`
- `ALTER SYSTEM SET max_connections = 1000;`
- `INSERT INTO pg_catalog.pg_class (...)`
- `GRANT SUPERUSER TO malicious_user;`

---

### 4. Restrict Bulk Data Operations (`restrict_data_operations`)
**Severity:** Warning (logs warning, doesn't block)

Warns on:
- `DELETE FROM table;` without a WHERE clause (deletes ALL rows)
- `UPDATE table SET col = val;` without a WHERE clause (updates ALL rows)

**Warned patterns:**
- `DELETE FROM fw_orders;` — no WHERE clause
- `UPDATE fw_customers SET status = 'inactive';` — affects all rows

---

## Policy Set Configuration

| Setting | Value |
|---------|-------|
| Identifier | `db_devops_governance` |
| Type | `custom` |
| Action | `onstep` |
| Enabled | `true` |
| Scope | Project: `default_project` |

### Policy Severities in Set:

| Policy | Severity | Behavior |
|--------|----------|----------|
| Prevent DROP TABLE | Error | Blocks pipeline |
| Enforce Naming Conventions | Error | Blocks pipeline |
| Prevent Dangerous Operations | Error | Blocks pipeline |
| Restrict Bulk Data Operations | Warning | Logs warning, continues |

---

## Governed Pipeline: `flyway_governed_deploy`

### Flow:
```
Stage 1: Preview and Approve
  ├── Step Group: preview
  │   └── DBSchemaUpdateSQL → Generates pending SQL
  ├── HarnessApproval → Human reviews SQL output
  └── Step Group: deploy
      └── DBSchemaApply (Flyway) → Executes migration

Stage 2: Promote to QA
  ├── Step Group: qa_preview
  │   └── DBSchemaUpdateSQL → Shows what will run on QA
  ├── HarnessApproval → Approve QA deployment
  └── Step Group: qa_deploy
      └── DBSchemaApply (Flyway) → Migrates QA
```

### Key Step: `DBSchemaUpdateSQL`
This step generates a **preview** of what SQL Flyway will execute without actually running it. The output is available via:
```
<+execution.steps.preview.steps.preview_sql.output.sqlCommands>
```

This output is:
1. Shown to the approver in the approval message
2. Evaluated against OPA policies in the policy set
3. Used as a safety gate before any changes hit the database

---

## How to Use

### Running the Governed Pipeline

1. Navigate to **Pipelines** → `flyway_governed_deploy`
2. Click **Run**
3. The Preview SQL step shows what migrations are pending
4. **Review the SQL** in the approval step
5. If policies pass and you approve → migration executes
6. If a policy fails → pipeline is blocked with violation details

### Adding New Policies

1. Go to **Project Settings** → **Policies** (under Security & Governance)
2. Click **New Policy**
3. Use package `db_sql` and follow the pattern:

```rego
package db_sql

policies := [
  {
    "error_message": "Your descriptive error message here.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["your_regex_pattern"]
      }
    ]
  }
]

deny[msg] {
  some i, j, k, l
  policy := policies[i]
  type := input.dbInstance.type
  rule := policy.rules[j]
  type = rule.types[_]
  regex.match(lower(concat("", [".*", rule.regex[k], ".*"])), lower(input.sqlStatements[l]))
  msg := concat("", [
    "Policy violation:\n The following SQL statement:\n",
    input.sqlStatements[l],
    "\n\n Matches the blocked pattern: \n",
    rule.regex[k],
    "\n\n Reason: ",
    policy.error_message
  ])
}
```

4. Add the policy to the `db_devops_governance` policy set
5. Choose severity: `error` (blocks) or `warning` (logs only)

### Testing Policies

Use the violating migration example (`V14__violating_migration.sql`) to verify policies catch issues:
```sql
-- Should be BLOCKED:
DROP TABLE IF EXISTS fw_customers;
DELETE FROM fw_orders;
ALTER SYSTEM SET max_connections = 1000;
```

vs. the safe migration (`V14__safe_migration.sql`):
```sql
-- Should PASS:
CREATE TABLE fw_audit_log (...);
DELETE FROM fw_orders WHERE status = 'cancelled' AND created_at < NOW() - INTERVAL '90 days';
```

---

## OPA Input Schema

When Harness evaluates DB governance policies, it provides this input:

```json
{
  "sqlStatements": [
    "CREATE TABLE fw_audit_log (...);",
    "CREATE INDEX idx_fw_audit_log_table ON fw_audit_log(table_name);"
  ],
  "dbInstance": {
    "type": "jdbc:postgresql",
    "identifier": "flyway_dev",
    "name": "Flyway Dev"
  }
}
```

- `input.sqlStatements` — Array of individual SQL statements from the migration
- `input.dbInstance.type` — JDBC connection type (e.g., `jdbc:postgresql`, `jdbc:mysql`)
- `input.dbInstance.identifier` — Instance identifier in Harness

---

## Best Practices

### DO:
- Start with `warning` severity to test policies before enforcing
- Use `DBSchemaUpdateSQL` step to preview before applying
- Require manual approval for production deployments
- Keep regex patterns simple and well-documented
- Test policies with intentionally violating migrations first

### DON'T:
- Don't skip the preview step in production pipelines
- Don't set all policies to `error` initially (risk blocking valid migrations)
- Don't write overly broad regex that catches false positives
- Don't bypass governance with direct database access

### Recommended Policy Progression:
1. **Week 1:** All policies at `warning` severity — observe what gets flagged
2. **Week 2:** Move critical policies (DROP TABLE, DROP DATABASE) to `error`
3. **Week 3:** Move naming conventions to `error` after team alignment
4. **Week 4:** Full enforcement with all policies at appropriate severity

---

## Governance in CI/CD Flow

```
Feature Branch → PR Review → Merge to main
                                    │
                                    ▼
                    ┌────────────────────────────┐
                    │ flyway_governed_deploy      │
                    │                            │
                    │ 1. Preview SQL (dry run)   │
                    │ 2. OPA Policy Check ◄──────┼── Policy Set evaluates
                    │ 3. Manual Approval         │
                    │ 4. Apply to Dev            │
                    │ 5. Preview QA SQL          │
                    │ 6. Approve QA              │
                    │ 7. Apply to QA             │
                    └────────────────────────────┘
                                    │
                                    ▼
                    ┌────────────────────────────┐
                    │ Production Deploy           │
                    │ (separate pipeline/stage    │
                    │  with stricter approval)    │
                    └────────────────────────────┘
```

---

## Troubleshooting

### Policy not evaluating
- Ensure policy set is **enabled** (`enabled: true`)
- Verify the policy package is `db_sql` (not `db_governance` or similar)
- Check that the policy set type is `custom` with action `onstep`

### False positives
- Regex is case-insensitive (uses `lower()`) — account for this
- Use more specific patterns: `drop\\s+table` vs just `drop`
- Test regex at regex101.com before adding to policies

### Policy passes but should block
- Check that `input.dbInstance.type` matches (e.g., `jdbc:postgresql`)
- Verify the SQL is split into individual statements (not one big string)
- Ensure policy severity is `error` (not `warning`)
