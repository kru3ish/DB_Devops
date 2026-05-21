# Harness Database DevOps - Complete Implementation

End-to-end Database DevOps setup using Harness: Liquibase + Flyway + IaCM on PostgreSQL/AWS.

## Documentation

| File | Description |
|------|-------------|
| [docs/presentation.html](docs/presentation.html) | Interactive HTML presentation (20 slides) - open in browser |
| [docs/Harness_DB_DevOps_Guide.pptx](docs/Harness_DB_DevOps_Guide.pptx) | PowerPoint presentation (18 slides) |
| [docs/USER_JOURNEY.md](docs/USER_JOURNEY.md) | Complete user journey guide (basics to advanced) |
| [docs/RUNBOOK.md](docs/RUNBOOK.md) | Setup runbook with all resources created |
| [docs/IACM_DETAILED.md](docs/IACM_DETAILED.md) | Detailed IaCM implementation (Terraform, errors, fixes) |

## What's Covered

- **IaCM**: Self-contained Terraform provisioning VPC + RDS on AWS
- **Liquibase**: changelog.yml + SQL migrations, context-based env filtering
- **Flyway**: Versioned SQL migrations, undo files, hotfix workflow
- **Pipelines**: Deploy, promote (Dev→QA→Prod), rollback, hotfix - all tested
- **Errors**: Every error encountered and how it was fixed (12+ issues documented)

## Quick Start

Open `docs/presentation.html` in your browser for the full walkthrough with keyboard navigation (arrow keys).
