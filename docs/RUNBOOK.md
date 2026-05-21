# DB DevOps + IaCM Setup Runbook

## Summary

This runbook documents a complete Harness Database DevOps + IaCM setup for PostgreSQL on AWS, created via the Harness API.

---

## Resources Created

| Resource | Type | Identifier | Details |
|----------|------|------------|---------|
| AWS Access Key Secret | Secret (placeholder) | `aws_access_key_id` | Update with real AWS access key |
| AWS Secret Key Secret | Secret (placeholder) | `aws_secret_access_key` | Update with real AWS secret key |
| RDS Master Password | Secret (placeholder) | `rds_master_password` | Update with real DB password |
| AWS Connector | Connector (Aws) | `aws_rds_connector` | ManualConfig, us-east-1 |
| Git Connector | Connector (Git) | `pg_db_schema_repo` | Points to Harness Code repo |
| JDBC Connector | Connector (JDBC) | `pg_rds_dev` | PostgreSQL, placeholder endpoint |
| Harness Code Repo | Repository | `pg_db_schema` | Schema + Terraform code |
| IaCM Workspace | Workspace | `rds_postgres_workspace` | OpenTofu 1.11.2, cost estimation enabled |
| DB Schema | DB DevOps Schema | `pg_schema` | Liquibase, Repository type |
| Dev Instance | DB Instance | `pg_dev` | Context: dev, branch: main |
| QA Instance | DB Instance | `pg_qa` | Context: qa, branch: main |
| Prod Instance | DB Instance | `pg_prod` | Context: prod, branch: main |
| Deploy Pipeline | Pipeline | `db_schema_deploy_pipeline` | DBSchemaApply + DBSchemaRollback |

---

## Git Repository Structure

**Repo:** `pg_db_schema` (Harness Code)
**URL:** `https://git.harness.io/Npsd6WrETY-Baq6iHeOHGw/default/default_project/pg_db_schema.git`

```
main branch:
  changelog.yml          # Liquibase databaseChangeLog (includeAll: sql)
  sql/V1__init.sql       # Creates users + orders tables
  terraform/main.tf      # OpenTofu code for RDS PostgreSQL

Branches:
  dev                    # Development branch (same as main)
  feature/add-orders-index  # Has sql/V2__add_orders_index.sql (index on orders.user_id)
  release/v1             # Release branch (same as main)
```

---

## Before You Can Run

### 1. Update Placeholder Secrets
Go to Project Settings > Secrets and update:
- `aws_access_key_id` - Your real AWS access key
- `aws_secret_access_key` - Your real AWS secret access key
- `rds_master_password` - A strong password for the RDS master user

### 2. Update IaCM Workspace Variables
Go to Infrastructure > Workspaces > `rds_postgres_workspace` > Variables and update:
- `vpc_id` - Your real VPC ID (e.g., `vpc-0abc123def456`)
- `subnet_ids` - Real subnet IDs as JSON array (e.g., `["subnet-aaa","subnet-bbb"]`)

### 3. Update JDBC Connector
After RDS is provisioned, update connector `pg_rds_dev` with the real endpoint:
```
jdbc:postgresql://<rds-endpoint>:5432/pgdbdevops?sslmode=disable
```

### 4. Ensure a Delegate is Running
DB DevOps pipeline steps require a Kubernetes delegate with:
- Network access to the RDS instance
- Docker image pull capability (for Liquibase container)

---

## Day-2 Workflow

### Developing Schema Changes

1. **Create a feature branch** from `main` in the `pg_db_schema` repo
2. **Add a new SQL migration** following naming convention: `sql/V<N>__description.sql`
3. **Use Liquibase contexts** in changeset comments to target environments:
   ```sql
   --changeset author:N context:dev,qa,prod
   CREATE TABLE ...;
   ```
4. **Open a Pull Request** to `main`
5. **Review & merge** - the changelog on `main` is the source of truth

### Deploying Schema Changes

1. **Run the pipeline** `db_schema_deploy_pipeline`
   - It applies changesets to the `dev` instance (context: `dev`)
   - On failure, it automatically rolls back 1 changeset
2. **For QA/Prod**, duplicate the pipeline stage or add parallel steps targeting `pg_qa` / `pg_prod`
3. **Contexts filter** which changesets apply to which environment

### Rollback

- **Automatic:** The pipeline's `DBSchemaRollback` step triggers on failure
- **Manual:** Create a pipeline run with just the rollback step, specifying:
  - `changeSetCount: N` to roll back N changesets, OR
  - `tag: <tag_name>` to roll back to a specific deployment tag

### Provisioning Infrastructure (IaCM)

1. Navigate to Infrastructure > Workspaces > `rds_postgres_workspace`
2. Create/run the IaCM pipeline: Init > Plan > (Approve) > Apply
3. After apply, note the `rds_endpoint` output and update the JDBC connector

---

## Architecture Diagram

```
[Git: pg_db_schema repo]
        |
        v
[DB Schema: pg_schema] -----> [changelog.yml + sql/*.sql]
        |
        |--- [Instance: pg_dev]  ---> JDBC --> RDS PostgreSQL (context: dev)
        |--- [Instance: pg_qa]   ---> JDBC --> RDS PostgreSQL (context: qa)
        |--- [Instance: pg_prod] ---> JDBC --> RDS PostgreSQL (context: prod)

[IaCM Workspace: rds_postgres_workspace]
        |
        v
[terraform/main.tf] ---> AWS RDS PostgreSQL (db.t3.micro, us-east-1)
```

---

## Org/Project Context

- **Account:** `Npsd6WrETY-Baq6iHeOHGw`
- **Organization:** `default`
- **Project:** `default_project`
