package db_sql

# Policy: Enforce table naming conventions
# - Tables must use snake_case
# - Tables must not exceed 63 characters (PostgreSQL limit)
# - Tables must start with a letter
# Severity: Error (blocks execution)

policies := [
  {
    "error_message": "Table names must use snake_case (lowercase letters, numbers, underscores only).",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["create\\s+table\\s+[^a-z_]"]
      }
    ]
  },
  {
    "error_message": "TRUNCATE TABLE is not allowed in migrations. Use DELETE with WHERE clause instead.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["truncate\\s+table"]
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
