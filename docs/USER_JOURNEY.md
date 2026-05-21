# Harness Database DevOps - Complete User Journey Guide

## From Zero to Hero: Everything You Need to Know

---

## Table of Contents

1. [What Even Is This?](#what-even-is-this)
2. [The Basics - Before You Touch Anything](#the-basics)
3. [Understanding the Building Blocks](#building-blocks)
4. [Setting Up Infrastructure (IaCM)](#iacm-setup)
5. [Liquibase Setup (Full Walkthrough)](#liquibase-setup)
6. [Flyway Setup (Full Walkthrough)](#flyway-setup)
7. [Day-2 Operations](#day-2-operations)
8. [Troubleshooting Guide](#troubleshooting)
9. [Architecture Reference](#architecture)

---

## What Even Is This? <a name="what-even-is-this"></a>

**Harness Database DevOps** lets you manage database schema changes (CREATE TABLE, ALTER TABLE, etc.) the same way you manage application code - through Git, pipelines, and automated deployments.

**Why do you need it?**
- No more running SQL scripts manually on production
- No more "who changed this table last week?"
- Version-controlled, auditable, rollback-capable database changes
- Deploy schema changes across Dev → QA → Prod with one pipeline

**Two migration tools supported:**
| | Liquibase | Flyway |
|---|---|---|
| Config file | `changelog.yml` (YAML/XML) | `flyway.conf` |
| Migration format | Changesets in changelog | Versioned SQL files (`V1__name.sql`) |
| Rollback | Explicit rollback SQL per changeset | Undo files (`U1__name.sql`) |
| Contexts | Built-in context filtering | N/A (use separate instances) |
| Best for | Complex multi-env with conditional deploys | Simple, SQL-first teams |

---

## The Basics - Before You Touch Anything <a name="the-basics"></a>

### What You Need

1. **A Harness Account** with DB DevOps module enabled
2. **A running Kubernetes delegate** (this is what actually executes your migrations)
3. **A database** (PostgreSQL, MySQL, etc.) accessible from the delegate
4. **A Git repository** (Harness Code or GitHub/GitLab) for your migration files

### Key Concepts (Dumbest to Smartest)

| Concept | What it is | Analogy |
|---------|-----------|---------|
| **Delegate** | A pod in your K8s cluster that runs Harness tasks | Your hands doing the work |
| **Connector** | Connection config (Git, JDBC, AWS, etc.) | A phone number to reach something |
| **Secret** | Encrypted credential (password, API key) | A safe for sensitive info |
| **DB Schema** | Definition of what migrations to track | The playbook |
| **DB Instance** | A target database + schema + branch combo | Where you deploy to |
| **Pipeline** | Automated workflow (steps in order) | Assembly line |
| **Step Group** | Container for DB DevOps steps with infra | The workbench |

### The Golden Rule

> Every DB DevOps pipeline step runs inside a **Step Group** with **KubernetesDirect** infrastructure. The step group needs a K8s connector (`account.sacluster`), and each step inside needs a container image connector (`account.harnessImage`).

---

## Understanding the Building Blocks <a name="building-blocks"></a>

### 1. Connectors - How Harness Talks to Things

| Connector Type | Purpose | Key Fields |
|---------------|---------|------------|
| **Git** | Pull migration files from repo | `url`, `connectionType: Repo`, auth |
| **JDBC** | Connect to the database | `url` (JDBC string), auth, `delegateSelectors` |
| **K8s (account.sacluster)** | Run containers on delegate cluster | namespace |
| **Docker (account.harnessImage)** | Pull container images | registry auth |
| **AWS** | Cloud provider access | credentials or delegate inheritance |

**JDBC URL Format:**
```
jdbc:postgresql://<host>:<port>/<database>
jdbc:mysql://<host>:<port>/<database>
```

**Critical:** JDBC connectors need `delegateSelectors` pointing to a delegate that has network access to the database.

### 2. Secrets

Secrets store sensitive values. Referenced as:
- Project level: `rds_master_password`
- Account level: `account.HARNESS_PAT`

### 3. The Delegate

The delegate is a long-running pod in your Kubernetes cluster. It:
- Executes pipeline steps
- Needs network access to your database
- Needs Docker image pull capability (for Liquibase/Flyway containers)
- Is selected via **delegate selectors** (tags like `ise-lab`, `aws`)

**If your pipeline hangs or connector test fails → check delegate connectivity first.**

---

## Setting Up Infrastructure (IaCM) <a name="iacm-setup"></a>

### What is IaCM?

Infrastructure as Code Management. Use Terraform/OpenTofu to provision your database (RDS, Cloud SQL, etc.) through Harness pipelines.

### Setup Steps

1. **Create an IaCM Workspace**
   - Terraform provider version (e.g., OpenTofu 1.11.2)
   - Repository connector + path to `.tf` files
   - Workspace variables (VPC ID, subnet IDs, etc.)
   - AWS connector for authentication

2. **Write Terraform Code** (`terraform/main.tf`)
   ```hcl
   resource "aws_db_instance" "pg" {
     identifier          = "pg-db-devops"
     engine              = "postgres"
     instance_class      = "db.t3.micro"
     allocated_storage   = 20
     publicly_accessible = true  # For demo; use private + VPN in prod
     skip_final_snapshot = true
     db_name             = "pgdbdevops"
     username            = "dbadmin"
     password            = var.db_password
   }
   ```

3. **Run the IaCM Pipeline**
   - Init → Plan → (Approve) → Apply
   - Note the RDS endpoint from outputs
   - Update your JDBC connector with the real endpoint

### IaCM Tips
- Use `InheritFromDelegate` AWS connector type if your delegate has IAM role
- Don't pin `engine_version` unless you verify it exists in your region
- If state gets corrupted → delete workspace → recreate → re-apply
- Cost estimation is a workspace setting (enable it for visibility)

---

## Liquibase Setup (Full Walkthrough) <a name="liquibase-setup"></a>

### Step 1: Create the Git Repository

Structure:
```
pg_db_schema/
├── changelog.yml          # Root changelog
├── sql/
│   ├── V1__init.sql       # First migration
│   └── V2__add_index.sql  # Second migration
└── terraform/
    └── main.tf            # (Optional) IaCM code
```

**changelog.yml:**
```yaml
databaseChangeLog:
  - includeAll:
      path: sql
```

**sql/V1__init.sql:**
```sql
--changeset author:1 context:dev,qa,prod
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL
);

CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id)
);
```

### Step 2: Create Connectors

**Git Connector** (for Harness Code repo):
- Type: `Git`
- URL: `https://git.harness.io/<account>/<org>/<project>/<repo>.git`
- Auth: username `harness`, password = `account.HARNESS_PAT`
- `executeOnDelegate: false`

**JDBC Connector** (for the database):
- Type: `JDBC` (capital letters!)
- URL: `jdbc:postgresql://<host>:5432/<database>`
- Auth: UsernamePassword
- `delegateSelectors: ["ise-lab"]` (must match your delegate's tags)

### Step 3: Create DB Schema

Via API:
```
POST /v1/orgs/{org}/projects/{project}/dbschema
```
```json
{
  "identifier": "pg_schema",
  "name": "PG Schema",
  "migrationType": "Liquibase",
  "type": "Repository",
  "changelog": {
    "connector": "pg_db_schema_repo",
    "location": "changelog.yml"
  }
}
```

### Step 4: Create DB Instances

One per environment:
```json
{
  "identifier": "pg_dev",
  "name": "PG Dev",
  "connector": "pg_rds_dev",
  "branch": "main",
  "context": "dev"
}
```

**Context** controls which changesets apply. A changeset with `context:dev` only runs on instances with context `dev`.

### Step 5: Create Pipeline

```yaml
pipeline:
  name: DB Schema Deploy
  identifier: db_schema_deploy
  stages:
    - stage:
        name: Apply to Dev
        type: Custom
        spec:
          execution:
            steps:
              - stepGroup:
                  name: db_ops
                  identifier: db_ops
                  steps:
                    - step:
                        type: DBSchemaApply
                        name: Apply Schema
                        identifier: apply_schema
                        spec:
                          connectorRef: account.harnessImage
                          dbSchema: pg_schema
                          dbInstance: pg_dev
                        timeout: 10m
                  stepGroupInfra:
                    type: KubernetesDirect
                    spec:
                      connectorRef: account.sacluster
                      namespace: harness-delegate-ng
```

### Liquibase Rollback

Add `DBSchemaRollback` step:
```yaml
- step:
    type: DBSchemaRollback
    name: Rollback
    spec:
      connectorRef: account.harnessImage
      dbSchema: pg_schema
      dbInstance: pg_dev
      changeSetCount: 1  # Roll back 1 changeset
```

**Important:** Rollback only works if changesets have explicit rollback SQL:
```sql
--changeset author:1
CREATE TABLE foo (...);
--rollback DROP TABLE foo;
```

Raw SQL without `--rollback` directives will fail on rollback.

---

## Flyway Setup (Full Walkthrough) <a name="flyway-setup"></a>

### Step 1: Create the Git Repository

Structure:
```
flyway_db_schema/
├── flyway.conf
└── sql/
    ├── V10__initial_schema.sql
    ├── V11__add_indexes.sql
    ├── V12__add_audit_columns.sql
    ├── U12__undo_audit_columns.sql    # Undo for V12
    ├── V13__hotfix_shipping.sql       # Feature migration
    └── U13__undo_hotfix_shipping.sql  # Undo for V13
```

**Naming Convention:**
- Forward: `V<version>__<description>.sql`
- Undo: `U<version>__<description>.sql`
- Double underscore between version and description!

**flyway.conf:**
```
flyway.locations=filesystem:sql
flyway.outOfOrder=true
flyway.ignoreMigrationPatterns=*:missing
```

### Step 2: Create Connectors

Same as Liquibase - you need:
- Git connector → pointing to the repo
- JDBC connector → pointing to the database (with delegate selectors!)

**Critical Gotcha:** If your Git connector URL doesn't match where the repo actually lives, Harness will clone stale/wrong data. Verify with the repo API.

### Step 3: Create DB Schema

```json
{
  "identifier": "flyway_schema",
  "name": "Flyway Schema",
  "migrationType": "Flyway",
  "type": "Repository",
  "changelog": {
    "connector": "flyway_db_schema_repo",
    "location": "sql"
  }
}
```

**Note:** For Flyway, `location` points to the **folder** containing migrations, not a changelog file.

### Step 4: Create DB Instances

Same API as Liquibase:
```json
{
  "identifier": "flyway_dev",
  "name": "Flyway Dev",
  "connector": "flyway_pg_dev",
  "branch": "main",
  "context": "dev"
}
```

### Step 5: Create Pipelines

**THE CRITICAL DIFFERENCE FROM LIQUIBASE:**

Every `DBSchemaApply` and `DBSchemaRollback` step for Flyway MUST have `migrationType: Flyway` in the spec:

```yaml
- step:
    type: DBSchemaApply
    name: Flyway Migrate
    spec:
      connectorRef: account.harnessImage
      migrationType: Flyway          # <-- THIS IS REQUIRED
      dbSchema: flyway_schema
      dbInstance: flyway_dev
    timeout: 10m
```

Without `migrationType: Flyway`, you get:
```
Steps of this type are only available when the DB Schema is of type Liquibase.
```

### Flyway Rollback

```yaml
- step:
    type: DBSchemaRollback
    name: Flyway Undo
    spec:
      connectorRef: account.harnessImage
      migrationType: Flyway
      dbSchema: flyway_schema
      dbInstance: flyway_dev
    timeout: 10m
```

**No `changeSetCount`!** Flyway undo automatically reverts the last applied migration using the corresponding `U<version>` file.

**If there's no undo file for the latest migration → rollback fails.**

### Flyway Hotfix Pattern

1. Create a hotfix branch: `hotfix/fix-name`
2. Add migration: `sql/V<next>__hotfix_description.sql`
3. Create a DB instance pointing to that branch
4. Run deploy pipeline targeting the hotfix instance
5. After verified, merge hotfix branch to main and add undo file

---

## Day-2 Operations <a name="day-2-operations"></a>

### Adding a New Migration

1. Create feature branch from `main`
2. Add new SQL file following naming convention
3. Open PR, get review, merge to main
4. Run deploy pipeline

### Promoting Across Environments

**Pipeline Pattern:** Sequential stages (Dev → QA → Prod)
- Each stage targets a different DB instance
- If any stage fails, subsequent stages don't run
- Each instance tracks its own migration state

### Rollback Scenarios

| Scenario | Liquibase | Flyway |
|----------|-----------|--------|
| Last changeset | `changeSetCount: 1` | Auto (uses U file) |
| Multiple changesets | `changeSetCount: N` | Run rollback N times |
| To specific version | `tag: <tag_name>` | Not directly supported |
| No rollback SQL | FAILS (expected) | FAILS (no U file) |

### Hotfix Workflow

1. Branch from main: `hotfix/urgent-fix`
2. Add migration with next version number
3. Deploy to hotfix instance (separate from normal flow)
4. Verify fix works
5. Merge hotfix back to main
6. Regular promotion picks it up

---

## Troubleshooting Guide <a name="troubleshooting"></a>

### Most Common Issues (ranked by frequency)

#### 1. "Steps of this type are only available when the DB Schema is of type Liquibase"
**Cause:** Missing `migrationType: Flyway` in pipeline step spec.
**Fix:** Add `migrationType: Flyway` to every `DBSchemaApply`/`DBSchemaRollback` step.

#### 2. Pipeline hangs forever / delegate not picking up task
**Cause:** Delegate selector mismatch or delegate is down.
**Fix:**
- Check delegate is running: `kubectl get pods -n harness-delegate-ng`
- Verify delegate selectors in connector match delegate tags
- Check `stepGroupInfra.connectorRef` is `account.sacluster` (K8s), NOT `account.harnessImage` (Docker)

#### 3. JDBC connector test fails
**Cause:** Network connectivity or credentials.
**Fix:**
- Is the DB accessible from delegate's network? (Security groups, VPC peering)
- Is the delegate selector correct in the connector?
- Are credentials (secret) correct?
- For RDS: is it publicly accessible or in same VPC as delegate?

#### 4. "ClassCastException" on pipeline run
**Cause:** `stepGroupInfra.connectorRef` is set to Docker connector instead of K8s.
**Fix:** Use `account.sacluster` (KubernetesDirect), not `account.harnessImage` (Docker).

#### 5. Flyway "column does not exist" / migration conflicts
**Cause:** Multiple schemas sharing same database without isolation.
**Fix:**
- Use table name prefixes (`fw_`, `liq_`) to avoid collisions
- Or use separate databases for each migration tool
- Or use PostgreSQL schemas (`currentSchema=xxx` in JDBC URL)

#### 6. Flyway "No undo migration found for version: X"
**Cause:** Missing `U<version>__*.sql` file.
**Fix:** Create the undo file in the repo and re-run.

#### 7. Flyway checksum mismatch after editing migration
**Cause:** You modified an already-applied migration file.
**Fix:** Flyway's built-in "Repair" step (runs automatically in Harness) updates checksums. If still failing, you may need to reset the flyway_schema_history.

#### 8. Git connector returns stale files
**Cause:** Connector URL doesn't match actual repo path.
**Fix:** Verify repo URL matches where Harness Code actually created it:
- Account-level: `https://git.harness.io/<account_id>/<repo>.git`
- Project-level: `https://git.harness.io/<account_id>/<org>/<project>/<repo>.git`

#### 9. "ChangeSetCount is not supported for flyway migration type"
**Cause:** Using `changeSetCount` in a Flyway rollback step.
**Fix:** Remove `changeSetCount` from the step spec. Flyway undo doesn't use it.

#### 10. Terraform "engine_version not available"
**Cause:** Pinned PostgreSQL version doesn't exist in your region.
**Fix:** Remove `engine_version` to let AWS choose default, or check available versions first.

---

## Architecture Reference <a name="architecture"></a>

### How It All Connects

```
┌─────────────────────────────────────────────────────────────────┐
│                        HARNESS PLATFORM                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────┐    ┌──────────────┐    ┌─────────────────────┐   │
│  │ Pipeline │───>│  Step Group  │───>│  DBSchemaApply Step │   │
│  └──────────┘    │ (K8s Infra)  │    │  - migrationType    │   │
│                  └──────────────┘    │  - dbSchema         │   │
│                         │            │  - dbInstance        │   │
│                         │            └─────────────────────┘   │
│                         v                                        │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                    DELEGATE (K8s Pod)                      │   │
│  │  - Runs Liquibase/Flyway container                        │   │
│  │  - Has network access to DB                               │   │
│  │  - Pulls images via account.harnessImage                  │   │
│  └───────────────────────┬──────────────────────────────────┘   │
│                           │                                      │
└───────────────────────────┼──────────────────────────────────────┘
                            │
                            v
┌───────────────────────────────────────────────┐
│              DATABASE (RDS/CloudSQL)            │
│                                                │
│  ┌─────────────────────────────────────────┐  │
│  │  flyway_schema_history / databasechangelog │  │
│  │  (tracks what's been applied)             │  │
│  └─────────────────────────────────────────┘  │
│                                                │
│  ┌─────────────────────────────────────────┐  │
│  │  Your actual tables (users, orders, etc) │  │
│  └─────────────────────────────────────────┘  │
└───────────────────────────────────────────────┘
```

### Pipeline YAML Anatomy

```yaml
pipeline:
  name: My DB Pipeline
  identifier: my_db_pipeline
  stages:
    - stage:
        name: Stage Name
        type: Custom              # Always "Custom" for DB DevOps
        spec:
          execution:
            steps:
              - stepGroup:
                  name: ops
                  identifier: ops
                  steps:
                    - step:
                        type: DBSchemaApply    # or DBSchemaRollback
                        name: Step Name
                        spec:
                          connectorRef: account.harnessImage  # Image pull
                          migrationType: Flyway  # ONLY for Flyway schemas
                          dbSchema: <schema_identifier>
                          dbInstance: <instance_identifier>
                        timeout: 10m
                  stepGroupInfra:
                    type: KubernetesDirect
                    spec:
                      connectorRef: account.sacluster  # K8s cluster
                      namespace: harness-delegate-ng   # Where delegate runs
```

### What Happens When You Run a Pipeline

1. **Pipeline starts** → Harness finds the stage
2. **Step Group** provisions a container on the K8s cluster (via delegate)
3. **Clone Codebase** → Git connector clones the repo
4. **Import ChangeSets** → Reads migration files, builds plan
5. **Preview SQL** → Shows what will be applied (for audit)
6. **Repair** (Flyway only) → Fixes checksum mismatches
7. **Apply Schema** → Actually runs the migrations against the DB
8. **On Failure** → Triggers rollback step (if configured)

---

## Quick Reference Card

### API Endpoints

| Action | Method | Endpoint |
|--------|--------|----------|
| Create Schema | POST | `/v1/orgs/{org}/projects/{project}/dbschema` |
| Create Instance | POST | `/v1/orgs/{org}/projects/{project}/dbschema/{schema}/instance` |
| Create Pipeline | POST | `/pipeline/api/pipelines?accountIdentifier=...` |
| Run Pipeline | POST | `/pipeline/api/pipeline/execute/{pipeline_id}?...` |
| Check Execution | GET | `/pipeline/api/pipelines/execution/v2/{execution_id}?...` |

### Headers Required

```
x-api-key: <PAT token>
Harness-Account: <account_id>  (for /v1/ endpoints)
Content-Type: application/json  (or application/yaml for pipelines)
```

### Connector Type Gotchas

| What you think | What it actually is |
|---------------|-------------------|
| `Jdbc` | `JDBC` (all caps) |
| Docker connector for stepGroupInfra | WRONG - use K8s connector |
| `account.harnessImage` for infra | WRONG - that's for image pull |
| `account.sacluster` for infra | CORRECT |

---

## Our Setup Summary

### Liquibase Stack
- **Repo:** `pg_db_schema` (Harness Code)
- **Schema:** `pg_schema` (Liquibase, changelog.yml)
- **Instances:** `pg_dev`, `pg_qa`, `pg_prod`
- **Connector:** `pg_rds_dev` → RDS `pgdbdevops`
- **Pipelines:** `db_schema_deploy_pipeline`, individual scenario pipelines

### Flyway Stack
- **Repo:** `flyway_db_schema` (Harness Code)
- **Schema:** `flyway_schema` (Flyway, location: sql)
- **Instances:** `flyway_dev`, `flyway_qa`, `flyway_prod`, `flyway_hotfix`
- **Connector:** `flyway_pg_dev` / `flyway_pg_rds` → RDS `pgdbdevops`
- **Pipelines:** `flyway_deploy_dev`, `flyway_full_promotion`, `flyway_rollback`, `flyway_hotfix_deploy`

### Infrastructure
- **RDS:** `pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com:5432`
- **Database:** `pgdbdevops`
- **User:** `dbadmin`
- **Delegate:** `aditya-delegate` (selectors: `ise-lab`, `aws`)
- **K8s namespace:** `harness-delegate-ng`
- **IaCM Workspace:** `rds_postgres_workspace` (OpenTofu 1.11.2)

---

## The TL;DR

1. **Database DevOps = Git + Pipelines + Your Database**
2. **You need: Delegate (running) + Connectors (Git + JDBC) + Schema + Instance + Pipeline**
3. **Liquibase uses changelog.yml, Flyway uses versioned SQL files**
4. **Pipeline step MUST be inside a stepGroup with KubernetesDirect infra**
5. **Flyway steps MUST have `migrationType: Flyway` in spec**
6. **Rollback needs explicit undo SQL (both tools)**
7. **If something fails, check: delegate → connector → credentials → network → SQL**
