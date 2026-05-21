package db_sql

# Policy: Prevent dangerous database operations
# - No DROP DATABASE
# - No ALTER SYSTEM
# - No modifications to system catalogs (pg_*)
# - No GRANT/REVOKE on superuser roles
# Severity: Error (blocks execution)

policies := [
  {
    "error_message": "DROP DATABASE is strictly forbidden in migrations.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["drop\\s+database"]
      }
    ]
  },
  {
    "error_message": "ALTER SYSTEM commands are not allowed in migrations. Use infrastructure configuration instead.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["alter\\s+system"]
      }
    ]
  },
  {
    "error_message": "Direct modification of PostgreSQL system catalogs (pg_*) is not allowed.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["(insert|update|delete)\\s+(into\\s+)?pg_"]
      }
    ]
  },
  {
    "error_message": "GRANT/REVOKE SUPERUSER is not allowed in migrations. Contact a DBA for privilege changes.",
    "rules": [
      {
        "types": ["jdbc:postgresql"],
        "regex": ["(grant|revoke)\\s+.*superuser"]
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
