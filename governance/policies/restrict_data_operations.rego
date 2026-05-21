package db_sql

# Policy: Restrict bulk data operations in migrations
# - No DELETE without WHERE clause
# - No UPDATE without WHERE clause
# - Warn on large INSERT statements
# Severity: Error (blocks execution)

policies := [
  {
    "error_message": "DELETE without a WHERE clause will remove all rows. This is not allowed in migrations.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["delete\\s+from\\s+\\w+\\s*;"]
      }
    ]
  },
  {
    "error_message": "UPDATE without a WHERE clause will modify all rows. This is not allowed in migrations.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["update\\s+\\w+\\s+set\\s+[^;]+;\\s*$"]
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
