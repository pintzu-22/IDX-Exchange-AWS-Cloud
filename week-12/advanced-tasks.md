# Week 12 — Advanced Tasks Report

## Overview

For the Week 12 Capstone, I selected and implemented two advanced tasks to improve the security and disaster recovery capabilities of the PropertyLite application:

- Task 73 — AWS Secrets Manager Integration
- Task 74 — RDS Snapshot Restore Drill

The supporting infrastructure was provisioned using Terraform.

---

## Task 73 — AWS Secrets Manager Integration

### Objective

The objective of this task was to securely manage database credentials without hardcoding usernames or passwords in the application source code.

### Implementation

I configured Amazon RDS to manage its master user credentials through AWS Secrets Manager.

The following settings were implemented:

- Enabled `manage_master_user_password` in the RDS Terraform configuration.
- Configured the ECS Task Execution Role with permission to retrieve the required RDS secret.
- Restricted secret access to the specific Secrets Manager ARN.
- Configured the ECS Task Definition to inject database credentials as environment variables.

The PropertyLite application retrieves its database credentials using:

```python
user=os.environ["DB_USER"]
password=os.environ["DB_PASSWORD"]
```

This allows the application to connect to RDS without storing database credentials directly in the source code or Docker Image.

### Validation

I launched an ECS Fargate standalone task to verify the database connection.

The task successfully retrieved the database credentials, connected to the private RDS instance, and initialized the Properties table.

![RDS Connection Success](screenshots/rds-connection-success.png)

After importing the sanitized dataset, I performed an additional application integration test.

| Validation Item | Result |
|---|---|
| Secrets Manager credential injection | Successful |
| Private RDS connection | Successful |
| RDS records | 55,209 |
| Properties API status | HTTP 200 |
| API returned records | 50 |

![API RDS Integration](screenshots/api-rds-integration-success.png)

### Security Benefits

- Database credentials are not hardcoded.
- AWS Secrets Manager manages the RDS master credentials.
- IAM permissions restrict access to the required secret.
- RDS remains in private subnets without public access.

### Limitations and Future Improvements

The application currently uses RDS master credentials. A dedicated read-only database user would further improve least-privilege access.

HTTPS should also be configured before exposing real property data through an external API.

### Key Takeaway

AWS Secrets Manager provides a secure way to manage sensitive credentials. Integrating Secrets Manager with ECS reduces the risk of exposing database passwords in application code or configuration files.

---

## Task 74 — RDS Snapshot Restore Drill

### Objective

The objective of this task was to evaluate the disaster recovery capability of Amazon RDS by creating a database snapshot, restoring it to a separate RDS instance, and verifying that the restored data could be successfully accessed.

### Original Database Configuration

| Configuration | Value |
|---|---|
| Database Identifier | propertylite-db |
| Database Engine | MySQL 8.4.11 |
| Instance Class | db.t3.micro |
| Allocated Storage | 20 GiB |
| Storage Type | gp3 |
| Encryption | Enabled |
| Public Access | Disabled |
| Backup Retention | 1 day |
| Total Property Records | 55,209 |

### Step 1 — Create an RDS Snapshot

I created an encrypted manual RDS snapshot using Terraform.

The snapshot was created from the original PropertyLite database without deleting or replacing the original instance.

| Snapshot Configuration | Value |
|---|---|
| Snapshot Name | propertylite-capstone-snapshot |
| Source Database | propertylite-db |
| Snapshot Type | Manual |
| Full Snapshot Size | 647.5 MiB |
| Status | Available |

![RDS Snapshot Available](screenshots/rds-snapshot-available.png)

### Step 2 — Restore the Database

I used the Terraform `aws_db_instance` resource with the `snapshot_identifier` setting to restore the snapshot into a separate RDS instance.

The restored instance was named `propertylite-db-restored`.

The restored database used:

- The same instance class as the original database.
- The existing private database subnet group.
- The existing RDS security group.
- Encrypted storage.
- No public access.
- Independently managed Secrets Manager credentials.

Both the original and restored database instances reached the Available state.

![RDS Restore Success](screenshots/rds-restore-success.png)

### Step 3 — Measure Recovery Time

I used the following command to measure the Terraform execution time:

```bash
time terraform apply
```

The measured results were:

| Measurement | Duration |
|---|---|
| RDS Resource Creation Time | 11 minutes 41 seconds |
| Total Terraform Execution Time | 11 minutes 50.04 seconds |

![RDS Restore Time](screenshots/rds-restore-time.png)

The RDS resource creation time represents the measured infrastructure restoration duration. The total Terraform execution time also includes Terraform planning and confirmation.

These measurements do not include subsequent application validation or production failover.

### Step 4 — Troubleshooting Terraform Configuration

During the restore validation setup, Terraform unexpectedly planned to replace the restored RDS instance.

The issue occurred because the restored database was encrypted, but `storage_encrypted` had not been explicitly specified in the Terraform configuration.

I resolved the issue by adding:

```hcl
storage_encrypted = true
```

After correcting the configuration, Terraform no longer planned to replace the restored instance.

| Terraform Plan | Add | Change | Destroy |
|---|---:|---:|---:|
| Before Fix | 2 | 0 | 1 |
| After Fix | 1 | 0 | 0 |

This prevented unnecessary database replacement and preserved the completed restoration.

### Step 5 — Validate Restored Data

I created a separate ECS Fargate Task Definition to validate the restored database.

The validation task used:

- The existing PropertyLite Docker Image.
- The restored database endpoint.
- Secrets Manager credentials for the restored database.
- An IAM policy restricted to the restored database secret.
- CloudWatch Logs to record the validation results.

The task executed the application's `load_properties()` function and verified the number of returned records.

**Validation Results:**

| Measurement | Original Database | Restored Database |
|---|---:|---:|
| Property Records | 55,209 | 55,209 |
| Database Connection | Successful | Successful |

- Record count match: 100%.
- ECS Task Exit Code: 0.
- Snapshot restore validation: Successful.

![RDS Restore Validation](screenshots/rds-restore-validation.png)

The results confirmed that the restored database was accessible and contained the expected number of property records.

### Step 6 — Resource Cleanup

After completing the validation, I disabled the restore drill using:

```bash
export TF_VAR_enable_restore_drill=false
terraform plan
terraform apply
```

The cleanup configuration was designed to remove the following temporary resources:

- Restored RDS instance.
- Manual RDS snapshot.
- Restore-specific IAM policy.
- Restore validation ECS Task Definition.

I verified that the restored database was removed and that the original PropertyLite database remained available.

### Recovery Assessment

The restore drill demonstrated that an RDS database could be restored from a snapshot in approximately 12 minutes.

The restored database was successfully accessed through a separate ECS validation task and contained the same number of property records as the original database.

**Limitations:**

- Deliberate row deletion or corruption was not performed.
- Individual record recovery and record-by-record comparison were not tested.
- Production application failover was not performed.
- The measured restoration time represents database infrastructure recovery rather than the complete application Recovery Time Objective (RTO).
- A formal Recovery Point Objective (RPO) was not established.

The exercise successfully verified snapshot restoration, database connectivity, and record count consistency. A future restore drill could include deliberate data deletion in an isolated test database to verify individual record recovery.

### Key Takeaway

RDS snapshots provide a practical mechanism for database backup and disaster recovery. Terraform makes the restoration process repeatable, while ECS and CloudWatch provide a way to validate restored data without exposing database credentials.

---

## Final Results

| Advanced Task | Result |
|---|---|
| Task 73 — Secrets Manager Integration | Completed |
| Task 74 — RDS Snapshot Restoration | Successful |
| Restored Database Records | 55,209 |
| Record Count Match | 100% |
| RDS Resource Restoration Time | 11m 41s |
| Total Terraform Execution Time | 11m 50.04s |
| Deliberate Data Deletion Test | Not performed |
| Temporary Restore Resources | Removed |

