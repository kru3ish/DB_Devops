# Harness Database DevOps - Complete Implementation

End-to-end Database DevOps setup using Harness: **Liquibase + Flyway + IaCM** on PostgreSQL/AWS.

---

## Repository Structure

```
DB_Devops/
├── README.md
├── liquibase/                     # Liquibase migration repo
│   ├── changelog.yml              # Root changelog (includeAll: sql)
│   ├── sql/
│   │   └── V1__init.sql           # Creates users + orders tables
│   └── terraform/
│       └── main.tf                # Self-contained AWS infra (VPC + RDS)
├── flyway/                        # Flyway migration repo
│   ├── flyway.conf                # Flyway config (locations, outOfOrder)
│   └── sql/
│       ├── V10__initial_schema.sql      # fw_customers, fw_products, fw_orders, fw_order_items
│       ├── V11__add_indexes.sql         # Performance indexes
│       ├── V12__add_audit_columns.sql   # updated_at + triggers
│       ├── U12__undo_audit_columns.sql  # Undo for V12
│       ├── V13__hotfix_add_shipping_address.sql  # Hotfix migration
│       └── U13__undo_hotfix_shipping_address.sql # Undo for V13
├── pipelines/                     # All pipeline YAMLs
│   ├── db_schema_deploy_pipeline.yaml   # Liquibase deploy + rollback
│   ├── flyway_deploy_dev.yaml           # Flyway deploy to Dev
│   ├── flyway_full_promotion.yaml       # Flyway Dev → QA → Prod
│   ├── flyway_rollback.yaml             # Flyway undo last migration
│   └── flyway_hotfix_deploy.yaml        # Flyway hotfix branch deploy
├── connectors/                    # Harness connector configurations
│   ├── pg_db_schema_repo.json     # Git connector (Liquibase repo)
│   ├── flyway_db_schema_repo.json # Git connector (Flyway repo)
│   ├── pg_rds_dev.json            # JDBC connector (Liquibase)
│   ├── flyway_pg_dev.json         # JDBC connector (Flyway Dev)
│   └── flyway_pg_rds.json         # JDBC connector (Flyway QA/Prod)
├── schemas/                       # DB DevOps schema & instance configs
│   ├── flyway_schema.json         # Flyway DB schema definition
│   ├── instance_flyway_dev.json   # Dev instance config
│   ├── instance_flyway_qa.json    # QA instance config
│   ├── instance_flyway_prod.json  # Prod instance config
│   └── instance_flyway_hotfix.json # Hotfix instance config
└── docs/                          # Documentation & presentations
    ├── presentation.html          # Interactive HTML presentation (20 slides)
    ├── Harness_DB_DevOps_Guide.pptx # PowerPoint (18 slides)
    ├── USER_JOURNEY.md            # Complete guide (basics → advanced)
    ├── RUNBOOK.md                 # Setup runbook
    └── IACM_DETAILED.md           # IaCM deep-dive (Terraform, errors, fixes)
```

---

## What Was Built

### Infrastructure (IaCM)
- Self-contained Terraform provisioning: VPC + Subnets + IGW + Security Group + RDS PostgreSQL
- OpenTofu 1.11.2 workspace with InheritFromDelegate AWS connector
- Pipeline: Init → Plan → Approve → Apply

### Liquibase Stack
- **Repo:** `pg_db_schema` on Harness Code
- **Schema:** `pg_schema` (type: Liquibase, changelog.yml)
- **Instances:** `pg_dev`, `pg_qa`, `pg_prod` (context-based filtering)
- **Pipeline:** Deploy with auto-rollback on failure

### Flyway Stack
- **Repo:** `flyway_db_schema` on Harness Code
- **Schema:** `flyway_schema` (type: Flyway, location: sql folder)
- **Instances:** `flyway_dev`, `flyway_qa`, `flyway_prod`, `flyway_hotfix`
- **Pipelines:** Deploy, Full Promotion, Rollback (undo), Hotfix Deploy

---

## Pipeline Results (All Tested)

| Pipeline | Type | Status |
|----------|------|--------|
| `db_schema_deploy_pipeline` | Liquibase Deploy | ✅ PASS |
| `flyway_deploy_dev` | Flyway Deploy to Dev | ✅ PASS |
| `flyway_full_promotion` | Flyway Dev→QA→Prod | ✅ PASS |
| `flyway_hotfix_deploy` | Flyway Hotfix Branch | ✅ PASS |
| `flyway_rollback` | Flyway Undo (U13) | ✅ PASS |
| IaCM Provision | Terraform Apply | ✅ PASS |

---

## Key Technical Details

- **RDS Endpoint:** `pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com:5432`
- **Database:** `pgdbdevops`
- **Delegate:** `aditya-delegate` (selectors: `ise-lab`, `aws`)
- **K8s Namespace:** `harness-delegate-ng`
- **Flyway tables use `fw_` prefix** to avoid collision with Liquibase tables

---

## Quick Start

1. Open `docs/presentation.html` in a browser for the full interactive walkthrough
2. Review pipeline YAMLs in `pipelines/` to understand the pipeline structure
3. Check `docs/IACM_DETAILED.md` for Terraform details and all errors encountered
4. See `docs/USER_JOURNEY.md` for the complete beginner-to-advanced guide

---

## Critical Rules (from hard-won experience)

1. `JDBC` not `Jdbc` for connector type
2. `account.sacluster` for stepGroupInfra (K8s), NOT `account.harnessImage` (Docker)
3. `migrationType: Flyway` MUST be in every Flyway pipeline step spec
4. No `changeSetCount` for Flyway rollback
5. Git connector URL must exactly match the actual repo path
6. JDBC connectors need `delegateSelectors` pointing to delegate with DB access
7. Flyway undo files must exist on the branch the instance reads from
