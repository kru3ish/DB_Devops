package db_sql

# Policy: Prevent DROP TABLE statements on PostgreSQL databases
# Severity: Error (blocks execution)

policies := [
  {
    "error_message": "DROP TABLE is not allowed. Use a migration to safely remove tables with proper backup procedures.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["drop\\s+table"]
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
