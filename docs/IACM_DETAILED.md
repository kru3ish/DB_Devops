# IaCM (Infrastructure as Code Management) - Detailed Implementation

## What We Built

A complete self-contained AWS infrastructure stack provisioned through Harness IaCM:

- **VPC** with CIDR 10.0.0.0/16
- **2 Public Subnets** (us-west-2a, us-west-2b)
- **Internet Gateway** + Route Tables
- **Security Group** (port 5432 open to 0.0.0.0/0 for demo)
- **DB Subnet Group**
- **RDS PostgreSQL Instance** (db.t3.micro, publicly accessible)

---

## IaCM Workspace Configuration

| Setting | Value |
|---------|-------|
| Workspace ID | `rds_postgres_workspace` |
| Provider | OpenTofu 1.11.2 |
| Repository | `pg_db_schema` (Harness Code) |
| Terraform Path | `terraform/` |
| Branch | `main` |
| AWS Connector | `account.AWS_Connector` (InheritFromDelegate) |
| Cost Estimation | Enabled |
| Delegate Selector | `ise-lab` |

### Workspace Variables

| Variable | Type | Value |
|----------|------|-------|
| `db_password` | Secret | `rds_master_password` |
| `vpc_id` | String | `dummy` (not used - TF creates its own VPC) |
| `subnet_ids` | String | `["dummy"]` (not used - TF creates its own subnets) |

---

## Terraform Code (`terraform/main.tf`)

```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

# Dummy variables (workspace passes them but TF doesn't use them)
variable "vpc_id" { default = "" }
variable "subnet_ids" { default = [] }
variable "db_password" {
  type      = string
  sensitive = true
}

# ─── VPC ──────────────────────────────────────────────
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = { Name = "pg-db-devops-vpc" }
}

# ─── SUBNETS ─────────────────────────────────────────
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-west-2a"
  map_public_ip_on_launch = true
  tags = { Name = "pg-db-devops-subnet-a" }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "us-west-2b"
  map_public_ip_on_launch = true
  tags = { Name = "pg-db-devops-subnet-b" }
}

# ─── INTERNET GATEWAY ────────────────────────────────
resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "pg-db-devops-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
  tags = { Name = "pg-db-devops-rt" }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

# ─── SECURITY GROUP ──────────────────────────────────
resource "aws_security_group" "rds" {
  name_prefix = "pg-db-devops-sg-"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Open for demo - restrict in prod!
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "pg-db-devops-sg" }
}

# ─── DB SUBNET GROUP ────────────────────────────────
resource "aws_db_subnet_group" "pg" {
  name       = "pg-db-devops-subnetgrp-v2"
  subnet_ids = [aws_subnet.public_a.id, aws_subnet.public_b.id]
  tags       = { Name = "pg-db-devops-subnetgrp" }
}

# ─── RDS INSTANCE ────────────────────────────────────
resource "aws_db_instance" "pg" {
  identifier              = "pg-db-devops"
  engine                  = "postgres"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  db_name                 = "pgdbdevops"
  username                = "dbadmin"
  password                = var.db_password
  db_subnet_group_name    = aws_db_subnet_group.pg.name
  vpc_security_group_ids  = [aws_security_group.rds.id]
  publicly_accessible     = true
  skip_final_snapshot     = true
  backup_retention_period = 0
  tags                    = { Name = "pg-db-devops" }
}

# ─── OUTPUTS ─────────────────────────────────────────
output "rds_endpoint" {
  value = aws_db_instance.pg.endpoint
}

output "rds_address" {
  value = aws_db_instance.pg.address
}

output "vpc_id" {
  value = aws_vpc.main.id
}
```

---

## IaCM Pipeline

The IaCM pipeline runs the standard Terraform workflow:

```
Init → Plan → (Manual Approval) → Apply
```

### Pipeline YAML Structure

```yaml
pipeline:
  name: IaCM Provision RDS
  identifier: iacm_provision_rds
  stages:
    - stage:
        name: Provision
        type: IACM
        spec:
          workspace: rds_postgres_workspace
          execution:
            steps:
              - step:
                  type: IACMTerraformPlugin
                  name: Init
                  spec:
                    command: init
              - step:
                  type: IACMTerraformPlugin
                  name: Plan
                  spec:
                    command: plan
              - step:
                  type: IACMApproval
                  name: Approve
              - step:
                  type: IACMTerraformPlugin
                  name: Apply
                  spec:
                    command: apply
```

---

## Step-by-Step: What We Did

### 1. Created the IaCM Workspace

- Went to Infrastructure > Workspaces
- Created `rds_postgres_workspace`
- Selected OpenTofu 1.11.2
- Connected to `pg_db_schema` repo, path `terraform/`
- Set AWS connector to `account.AWS_Connector` (InheritFromDelegate)
- Added workspace variables for `db_password`, `vpc_id`, `subnet_ids`

### 2. Wrote Self-Contained Terraform

- Initially tried using existing VPC/subnets passed via workspace variables
- Hit issues with subnet availability, security groups, etc.
- Refactored to be **fully self-contained**: creates its own VPC, subnets, IGW, SG, everything
- Kept dummy `vpc_id`/`subnet_ids` variable declarations so workspace `-var` flags don't error

### 3. Ran the Pipeline

- **Run 1-5:** Failed due to engine_version issues
- **Run 6-10:** Failed due to password characters, subnet group conflicts
- **Run 11-15:** Failed due to state issues after manual deletions
- **Run 16:** Deleted workspace, recreated fresh
- **Run 17:** SUCCESS - full infrastructure provisioned

### 4. Got the Endpoint

After successful apply:
```
rds_endpoint = "pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com:5432"
rds_address  = "pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com"
vpc_id       = "vpc-0xxxxxx"
```

### 5. Updated JDBC Connector

Updated `pg_rds_dev` connector with the real RDS endpoint:
```
jdbc:postgresql://pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com:5432/pgdbdevops
```

---

## Errors Encountered & Resolutions

### Error 1: PostgreSQL engine_version not available

```
Error: creating RDS DB Instance: InvalidParameterCombination:
Cannot find version 15.4 for postgres
```

**Tried:** 15.4, 15.7, 16.4 — none available in us-west-2

**Fix:** Remove `engine_version` entirely. AWS picks the default version for the region.

```hcl
# WRONG:
engine_version = "15.4"

# RIGHT:
# (just don't include engine_version at all)
```

---

### Error 2: Invalid RDS Master Password

```
Error: creating RDS DB Instance: InvalidParameterValue:
The parameter MasterUserPassword is not a valid password because it contains...
```

**Cause:** Password secret contained `/`, `@`, `"`, or space characters.

**Fix:** Use only alphanumeric characters + simple special chars (`!#$%^&*`).

---

### Error 3: DBSubnetGroupAlreadyExists

```
Error: creating RDS DB Subnet Group: DBSubnetGroupAlreadyExists:
DB Subnet Group 'pg-db-devops-subnetgrp' already exists
```

**Cause:** Orphaned subnet group from a previous failed run (TF created it but then failed on the RDS, leaving the subnet group behind).

**Fix:** Rename the subnet group in Terraform to `pg-db-devops-subnetgrp-v2`.

---

### Error 4: Undeclared Variables

```
Error: Value for undeclared variable
A variable named "vpc_id" was assigned but not declared.
```

**Cause:** Workspace passes `-var vpc_id=xxx -var subnet_ids=xxx` but after refactoring to self-contained TF, we removed the variable declarations.

**Fix:** Add dummy variable declarations:
```hcl
variable "vpc_id" { default = "" }
variable "subnet_ids" { default = [] }
```

---

### Error 5: AWS Credentials Invalid (401)

```
Error: error configuring Terraform AWS Provider:
failed to get shared config: invalid credentials
```

**Cause:** The project-level `aws_rds_connector` used ManualConfig with placeholder secrets that weren't updated.

**Fix:** Switched workspace to use `account.AWS_Connector` which uses InheritFromDelegate. The delegate has an IAM role attached via the EKS node.

---

### Error 6: State Out of Sync

```
Error: error reading Security Group: InvalidGroup.NotFound
```

**Cause:** User manually deleted VPC and security group in AWS console while Terraform state still tracked them.

**Fix:**
1. Deleted the IaCM workspace (which deletes state)
2. Recreated workspace with same configuration
3. Re-ran pipeline from scratch (Init → Plan → Apply)

---

### Error 7: JDBC Connector Can't Reach RDS

After RDS was provisioned, the JDBC connector test failed — delegate couldn't connect.

**Root Causes:**
1. RDS was in a private subnet (not publicly accessible)
2. Security group didn't allow inbound on 5432
3. Connector didn't have delegate selector

**Fix (three changes):**
1. Set `publicly_accessible = true` on the RDS instance
2. Security group ingress: `0.0.0.0/0` on port 5432
3. Added `delegateSelectors: ["ise-lab"]` to JDBC connector

---

## Key Learnings for IaCM

### DO:
- Use `InheritFromDelegate` AWS connector type when delegate has IAM role
- Make Terraform self-contained (create all dependencies)
- Keep dummy variable declarations if workspace passes variables you don't use
- Enable cost estimation for visibility
- Use `skip_final_snapshot = true` for dev/demo environments

### DON'T:
- Don't pin `engine_version` unless you've verified it exists in your region
- Don't use passwords with special chars that RDS rejects
- Don't manually delete AWS resources while IaCM manages them
- Don't use the project-level AWS connector if credentials are placeholders

### IF STATE GETS CORRUPTED:
1. Delete the workspace in Harness UI
2. Manually clean up any orphaned AWS resources
3. Recreate workspace with same configuration
4. Run pipeline from Init → Plan → Apply

---

## Current Infrastructure State

```
Resource                          Status      Details
─────────────────────────────────────────────────────────────
VPC (10.0.0.0/16)               ACTIVE      pg-db-devops-vpc
Subnet A (10.0.1.0/24)          ACTIVE      us-west-2a
Subnet B (10.0.2.0/24)          ACTIVE      us-west-2b
Internet Gateway                 ACTIVE      pg-db-devops-igw
Route Table                      ACTIVE      0.0.0.0/0 → IGW
Security Group                   ACTIVE      5432 open to 0.0.0.0/0
DB Subnet Group                  ACTIVE      pg-db-devops-subnetgrp-v2
RDS Instance                     ACTIVE      pg-db-devops (db.t3.micro)

Endpoint: pg-db-devops.cvmooc4ymezl.us-west-2.rds.amazonaws.com:5432
Database: pgdbdevops
Username: dbadmin
Region:   us-west-2
```

---

## Destroy Pipeline

To tear down all infrastructure:

```yaml
pipeline:
  name: IaCM Destroy RDS
  stages:
    - stage:
        type: IACM
        spec:
          workspace: rds_postgres_workspace
          execution:
            steps:
              - step:
                  type: IACMTerraformPlugin
                  name: Plan Destroy
                  spec:
                    command: plan-destroy
              - step:
                  type: IACMApproval
                  name: Approve Destroy
              - step:
                  type: IACMTerraformPlugin
                  name: Destroy
                  spec:
                    command: destroy
```

This will remove: RDS → Subnet Group → Security Group → Route Tables → IGW → Subnets → VPC (in reverse dependency order).
