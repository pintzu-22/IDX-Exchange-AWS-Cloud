# Week 12 — Capstone Project: PropertyLite Cloud Deployment

## Objective

The goal of this capstone project is to integrate the AWS services and cloud engineering concepts learned throughout the internship into a complete cloud-based application.

The PropertyLite API is designed to run on Amazon ECS Fargate behind an Application Load Balancer and retrieve property data from Amazon RDS MySQL. Terraform is used to manage the infrastructure, GitHub Actions is used for automated deployment, and Amazon CloudWatch is used for monitoring.

---

## 1. Architecture Design

The architecture combines the infrastructure and services implemented in previous weeks.

| Component | AWS Service | Purpose |
|---|---|---|
| Networking | Amazon VPC | Provides an isolated network environment |
| Public Subnets | Amazon VPC | Host the Application Load Balancer and NAT Gateway |
| Private Subnets | Amazon VPC | Host ECS tasks and the RDS database |
| Internet Access | NAT Gateway | Allows private resources to access the internet when needed |
| Load Balancing | Application Load Balancer | Routes incoming requests to ECS tasks |
| Compute | Amazon ECS Fargate | Runs the containerized PropertyLite API |
| Container Registry | Amazon ECR | Stores Docker images |
| Database | Amazon RDS MySQL | Stores property data |
| Security | IAM and Security Groups | Controls permissions and network access |
| Credential Management | AWS Secrets Manager | Securely manages database credentials |
| CI/CD | GitHub Actions and OIDC | Automates application deployment |
| Monitoring | CloudWatch and SNS | Monitors performance and sends alerts |
| Temporary Data Storage | Amazon S3 | Securely stores the sanitized SQL file during database import |

### Architecture Documentation

- [Architecture Diagram](Architecture%20Diagram.png)
- [Detailed Architecture Documentation](architecture.md)
- [Advanced Tasks Report](advanced-tasks.md)

---

## 2. Infrastructure as Code — Terraform

I prepared the AWS infrastructure using Terraform to make the environment reproducible and easier to manage.

### Terraform Files

| File | Purpose |
|---|---|
| `main.tf` | VPC, subnets, NAT Gateway, ECS cluster, task definition, and service |
| `security.tf` | Security groups and network access rules |
| `database.tf` | RDS MySQL database configuration |
| `ecr.tf` | Amazon ECR repository |
| `alb.tf` | Application Load Balancer, listener, and target group |
| `monitoring.tf` | CloudWatch logs, dashboard, alarm, and SNS |
| `cicd.tf` | GitHub OIDC and deployment IAM role |
| `data_import.tf` | Private S3 bucket, encryption, public access restrictions, and IAM import role |
| `restore_drill.tf` | RDS snapshot, database restoration, and restore validation resources |

### Terraform Validation and Deployment

I initialized, formatted, validated, and deployed the AWS infrastructure using Terraform.

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

**Results:**

- Terraform configuration passed validation successfully.
- Initially provisioned 48 infrastructure resources.
- Added five resources to support secure S3-to-RDS data import.
- Successfully updated the ECS service's desired count from 0 to 2.
- Provisioned temporary resources for the RDS snapshot restore drill.

All infrastructure changes were reviewed using `terraform plan` before applying them.


---

## 3. PropertyLite Application Update

The original PropertyLite Flask application retrieved property data from a local file.

For the capstone project, I modified the `load_properties()` function to retrieve property data from a MySQL database using PyMySQL.

Database connection settings are provided through environment variables:

- `DB_HOST`
- `DB_NAME`
- `DB_USER`
- `DB_PASSWORD`

The ECS task definition is configured to retrieve database credentials from AWS Secrets Manager instead of hardcoding them in the application.

The existing API endpoints were preserved:

| Endpoint | Purpose |
|---|---|
| `/health` | Checks application health |
| `/properties` | Retrieves property records |
| `/properties/<listing_id>` | Retrieves a specific property |

### Local Docker Test

I built the Docker image and tested the application locally.

The `/health` endpoint returned a successful response, confirming that the containerized Flask application could start correctly.

The database-connected API was successfully tested after the sanitized dataset was imported into Amazon RDS.

The application successfully retrieved 55,209 records from RDS, and the `/properties` endpoint returned HTTP 200 with 50 property records during the internal integration test.

The Docker image also includes `init_db.py` and `import_data.py` to support database initialization and data import using ECS standalone tasks.

![Local Docker Health Check](screenshots/docker-health-check.png)

---

## 4. Data Preparation and Sanitization

### 4.1 — Local MySQL Setup

Before deploying the database to AWS, I prepared the property dataset using a local MySQL database.

I created a dedicated staging database:

```sql
CREATE DATABASE IF NOT EXISTS propertylite_staging;
```

I also created a restricted MySQL user with permissions limited to the staging database to avoid affecting existing databases.

### 4.2 — Raw Data Import

I imported the original property SQL file into the local staging database.

```bash
mysql -u property_loader -p propertylite_staging < ../rets_property.sql
```

The original dataset contained:

- 55,212 records
- 126 columns
- Approximately 628 MB of SQL data

### 4.3 — Missing Values Check

I checked the seven columns required by the PropertyLite API for missing values.

| Column | Missing Values |
|---|---:|
| Listing ID | 0 |
| City | 89 |
| Bedrooms | 104 |
| Bathrooms | 14 |
| Square Feet | 92 |
| Price | 0 |
| Status | 0 |

Missing values were preserved instead of replacing them with artificial values.

### 4.4 — Duplicate Records Check

I checked whether each property had a unique Listing ID.

```sql
SELECT
    COUNT(*) AS total_rows,
    COUNT(L_ListingID) AS non_null_ids,
    COUNT(DISTINCT L_ListingID) AS unique_ids
FROM rets_property;
```

**Result:**

- Total records: 55,212
- Unique Listing IDs: 55,209
- Redundant records: 3
- Missing or blank Listing IDs: 0

I identified three Listing IDs that appeared twice. Each pair contained identical values across the seven required columns.

I used `SELECT DISTINCT` to remove the redundant records when creating the new dataset.

### 4.5 — Create the Properties Table

I created a new `Properties` table containing only the seven columns required by the API.

```sql
CREATE TABLE Properties (
    L_ListingID VARCHAR(255) NOT NULL,
    L_City VARCHAR(50),
    L_Keyword2 INT,
    LM_Dec_3 DECIMAL(4,1),
    LM_Int2_3 INT,
    L_SystemPrice INT,
    L_Status VARCHAR(50),
    PRIMARY KEY (L_ListingID)
);
```

The original `rets_property` table was preserved without modification.

### 4.6 — Data Validation and Export

After removing redundant records and unnecessary columns, I validated the cleaned table and exported it using `mysqldump`.

| Metric | Before | After |
|---|---:|---:|
| Records | 55,212 | 55,209 |
| Columns | 126 | 7 |
| SQL File Size | 628 MB | 2.9 MB |
| Redundant Records | 3 | 0 |

The SQL file size was reduced by approximately 99.54%.

Both the original and cleaned SQL files were stored outside the GitHub repository to avoid accidental exposure of company data.

The cleaned dataset was successfully imported into Amazon RDS MySQL using a private S3 bucket and an ECS Fargate standalone task.

After verifying all 55,209 records in RDS, I deleted the temporary SQL file from S3 to minimize unnecessary data retention.

![Data Sanitization Validation](screenshots/data-sanitization-validation.png)

---

## 5. CI/CD Pipeline Configuration

I prepared a GitHub Actions workflow to automate the deployment of the PropertyLite application.

The workflow is designed to:

1. Trigger when application changes are pushed to the main branch.
2. Authenticate with AWS using OIDC.
3. Build a new Docker image.
4. Push the image to Amazon ECR.
5. Register an updated ECS task definition.
6. Deploy the updated application to Amazon ECS.

OIDC provides temporary AWS credentials without requiring permanent AWS access keys in GitHub.

### CI/CD Deployment Results

The GitHub Actions workflow was successfully tested against the final AWS environment.

| Deployment | Result | Duration |
|---|---|---|
| Initial PropertyLite deployment | Successful | 1m 4s |
| RDS data import scripts and S3 integration | Successful | 1m 44s |

Both deployments successfully authenticated with AWS using OIDC, built Docker images, pushed images to Amazon ECR, and updated the ECS task definition.

The second deployment included the database initialization script, data import script, and boto3 dependency.

![Initial CI/CD Deployment](screenshots/github-actions-success.png)

![Second CI/CD Deployment](screenshots/github-actions-data-import-success.png)

The ECS service was subsequently started using Task Definition Revision 3.

### Live CI/CD Deployment Test

I performed a live deployment test while two ECS Fargate tasks were running.

I updated the application version from 1.1 to 1.2 and pushed the change to the main branch. GitHub Actions automatically built a new Docker image, pushed it to Amazon ECR, and deployed the updated application to ECS.

**Validation Results:**

| Validation Item | Result |
|---|---|
| Previous Version | 1.1 |
| Updated Version | 1.2 |
| GitHub Actions | Successful |
| ECS Running Tasks | 2 |
| ALB Healthy Targets | 2 |
| API Health Check | HTTP 200 OK |

The deployment was completed without manually building or pushing the Docker image.

![Live GitHub Actions Deployment](screenshots/github-actions-live-deployment.png)

![ECS Deployment Success](screenshots/ecs-live-deployment-success.png)

![ALB Healthy Targets](screenshots/alb-live-deployment-healthy.png)

![API Version 1.2](screenshots/api-version-1.2-success.png)

---

## 6. Monitoring and Observability

I configured the following monitoring resources using Terraform:

- CloudWatch Log Group for ECS application logs.
- CloudWatch Dashboard for ECS CPU and memory utilization.
- CloudWatch Alarm for high CPU utilization.
- SNS email notifications.

### 6.1 — CloudWatch Monitoring Configuration

I configured a CloudWatch dashboard and CPU utilization alarm to monitor the final ECS Fargate service.

**Monitoring Configuration:**

- CPU Utilization and Memory Utilization metrics.
- CPU alarm threshold: 70%.
- Evaluation period: two consecutive one-minute periods.
- SNS topic for email notifications.
- ECS Cluster: `propertylite-capstone-cluster`
- ECS Service: `propertylite-capstone-service`
- Alarm: `propertylite-capstone-high-cpu`

![CloudWatch Dashboard](screenshots/cloudwatch-capstone-dashboard.png)

![CloudWatch Alarm](screenshots/cloudwatch-capstone-alarm.png)

### 6.2 — Simulated Alarm Test

I initially simulated an alarm state change using the AWS CLI to verify the SNS notification mechanism.

**Validation Results:**

- Successfully displayed real ECS CPU and memory metrics.
- Confirmed the SNS email subscription.
- Simulated an alarm state change using the AWS CLI.
- Verified that CloudWatch successfully executed the SNS notification action.
- Successfully received the alarm notification via email.

This initial test verified the notification mechanism without generating actual CPU load.

![Alarm Notification Test](screenshots/cloudwatch-alarm-test.png)

![SNS Email Notification](screenshots/sns-alarm-notification.png)

### 6.3 — Real CPU Stress Test

After verifying the SNS notification mechanism, I performed a real CPU stress test using Python.

I initially tested the `/health` endpoint, but CPU utilization did not reach the alarm threshold.

I then switched to the `/properties` endpoint with a non-matching city filter. This generated additional database and application workload without returning actual property records.

**Test Configuration:**

- Stress test script: `stress_test.py`
- Concurrent workers: 2
- Test duration: 300 seconds
- ECS running tasks: 2

**Test Results:**

| Measurement | Result |
|---|---:|
| Peak CPU Utilization | 96.03% |
| Peak Memory Utilization | 13.33% |
| CPU Alarm Threshold | 70% |
| First Triggering Datapoint | 70.17% |
| Second Triggering Datapoint | 95.91% |
| Successful Requests | 200 |
| Failed Requests | 0 |
| Success Rate | 100% |
| Alarm State Change | OK → ALARM |
| SNS Email Notification | Received |

CloudWatch automatically triggered the alarm after two consecutive datapoints reached the configured CPU threshold of 70%.

Unlike the initial simulated alarm test, this alarm was triggered by actual ECS CPU utilization.

![Real CPU Stress Test](screenshots/cloudwatch-real-cpu-spike.png)

![CloudWatch Alarm History](screenshots/cloudwatch-real-alarm-triggered.png)

![Stress Test Completed](screenshots/stress-test-completed.png)

![SNS Real Alarm Notification](screenshots/sns-real-alarm-notification.png)

**Key Takeaway:** CloudWatch provides visibility into application resource utilization, while SNS enables automated notifications. The real stress test confirmed that the monitoring system could detect high CPU utilization and automatically send alerts without manual intervention.

---

## 7. Advanced Tasks

### Task 73 — AWS Secrets Manager Integration

I configured Amazon RDS to manage database credentials using AWS Secrets Manager and configured ECS to retrieve the required credentials through its execution role.

**Results:**

- Database credentials are not hardcoded in the application.
- IAM permissions restrict access to the required secret.
- ECS successfully connected to the private RDS database.
- Database integration was successfully verified.

**Status:** Completed.

### Task 74 — RDS Snapshot Restore Drill

I created an encrypted RDS snapshot and restored it to a separate database instance using Terraform.

| Measurement | Result |
|---|---|
| Original Database Records | 55,209 |
| Restored Database Records | 55,209 |
| Record Count Match | 100% |
| RDS Resource Restoration Time | 11m 41s |
| Total Terraform Execution Time | 11m 50.04s |
| Restore Validation | Successful |

The restored database was successfully accessed through an independent ECS validation task.

The temporary restored RDS instance was removed after testing, while the original database remained available.

**Status:** Snapshot restoration and record count validation completed.

**Limitation:** The restore drill verified database recovery and record count consistency. Deliberate row deletion or corruption was not performed, and individual record recovery was not tested.

For detailed implementation steps, screenshots, troubleshooting, and recovery assessment, see the [Advanced Tasks Report](advanced-tasks.md).

---

## 8. Deployment and Integration Testing

### RDS Connection and Database Initialization

I launched an ECS Fargate standalone task using the existing task definition to initialize the RDS MySQL database.

The task retrieved database credentials from AWS Secrets Manager and connected to the private RDS instance without requiring a public IP address or an additional EC2 instance.

**Results:**

- Successfully connected to RDS MySQL.
- Created the `Properties` table.
- Verified the database connection through CloudWatch Logs.
- Confirmed that the table was empty before data import.

![RDS Connection Success](screenshots/rds-connection-success.png)

### RDS Data Import

I used a private S3 bucket as temporary storage for the sanitized property dataset. The S3 bucket, encryption settings, public access restrictions, and IAM import role were provisioned using Terraform.

An ECS Fargate standalone task downloaded the SQL file from S3 and imported the records into the private RDS MySQL database.

**Results:**

- Successfully downloaded the sanitized SQL file from S3.
- Imported all 55,209 property records into the RDS Properties table.
- Verified the record count through CloudWatch Logs.
- The ECS standalone task completed with Exit Code 0.
- No public database access or additional EC2 instance was required.

![RDS Data Import Success](screenshots/rds-data-import-success.png)

### ECS Service and API Integration Testing

I updated the ECS service's desired count from 0 to 2 using Terraform and verified that both Fargate tasks were running successfully.

**Validation Results:**

- ECS Service: 2 running tasks, 0 pending tasks.
- ALB Target Group: 2 healthy targets, 0 unhealthy targets.
- Health endpoint: HTTP 200 OK, version 1.1.
- RDS database: 55,209 property records.
- Properties API: HTTP 200 OK with 50 returned records.

The database integration was tested using Flask's test client inside an ECS standalone task to avoid transmitting real property data over an unencrypted external connection.

These results confirmed that PropertyLite successfully retrieves data from Amazon RDS instead of the local CSV file.

![ECS Service Running](screenshots/ecs-service-running.png)

![ALB Healthy Targets](screenshots/alb-healthy-targets.png)

![API Health Check](screenshots/alb-api-health-success.png)

![API RDS Integration](screenshots/api-rds-integration-success.png)

## 9. Troubleshooting and Debugging

### Debug 1 — OIDC Authentication Failure

**Issue:** GitHub Actions failed to assume the AWS IAM deployment role.

**Error:**
```
Not authorized to perform sts:AssumeRoleWithWebIdentity
```

**Root Cause:** The IAM trust policy used the old GitHub OIDC subject format, which did not include the Owner ID and Repository ID.

**Fix:** I retrieved the GitHub Owner ID and Repository ID using the GitHub API and updated the trust policy in `cicd.tf`.

I ran `terraform plan` and `terraform apply` to update the existing IAM role without recreating the infrastructure.

**Result:** After rerunning the GitHub Actions workflow, the deployment completed successfully in 1 minute and 4 seconds.

### Debug 2 — Unexpected RDS Replacement in Terraform

**Issue:** Terraform planned to replace the restored RDS instance when adding a new IAM policy.

**Root Cause:** The restored RDS instance was encrypted, but `storage_encrypted` was not explicitly specified in the Terraform configuration.

**Fix:** Added the following setting to `restore_drill.tf`:

```hcl
storage_encrypted = true
```

**Result:**

- Before: 2 to add, 0 to change, 1 to destroy.
- After: 1 to add, 0 to change, 0 to destroy.

The fix prevented unnecessary replacement of the restored RDS instance.

## 10. Resource Cleanup and Rebuild

### Prerequisites

- AWS account and configured AWS CLI credentials.
- Terraform.
- Git and GitHub Actions.
- Access to the authorized sanitized property dataset.
- Configured GitHub OIDC trust relationship.

### Infrastructure Setup

Navigate to the Terraform directory from the repository root:

```bash
cd week-12/terraform
```

Configure the required environment variables:

```bash
export TF_VAR_allowed_ip="YOUR_PUBLIC_IP/32"
export TF_VAR_alert_email="YOUR_EMAIL"
export TF_VAR_ecs_desired_count=0
export TF_VAR_enable_restore_drill=false
```

Initialize and deploy the infrastructure:

```bash
terraform init
terraform validate
terraform plan
terraform apply
```

### Application Deployment

The deployment workflow is located at:

`.github/workflows/deploy-capstone.yml`

The ECS service is initially created with a desired count of 0 because the ECR repository does not yet contain an application image.

Push application changes to the main branch to trigger the GitHub Actions deployment workflow.

The workflow builds the Docker image, pushes it to Amazon ECR, and updates the ECS task definition.

After the GitHub Actions deployment succeeds, the database can be initialized and populated before starting the ECS service.

### Database Initialization and Import

Initialize the RDS Properties table using an ECS standalone task.

Upload the authorized sanitized SQL file to the private S3 import bucket and execute the data import task using the restricted IAM import role.

Verify that the RDS database contains the expected number of records before deleting the temporary SQL file from S3.

### Start the ECS Service

```bash
export TF_VAR_ecs_desired_count=2

terraform plan
terraform apply
```

Verify that both ECS tasks are running and both ALB targets are healthy.

### Application Health Check

```bash
export ALB_URL=$(terraform output -raw propertylite_url)

curl -i "$ALB_URL/health"
```

Expected result: HTTP 200 OK.

### Resource Cleanup

Before destroying the environment, verify that the temporary S3 import bucket is empty and that all required screenshots and project documentation have been saved.

Review the planned resource deletion:

```bash
terraform plan -destroy
```

Destroy the Terraform-managed infrastructure:

```bash
terraform destroy
```

Review the AWS Console and billing information after cleanup to identify any remaining resources or unexpected charges.

### Rebuild Validation

To verify infrastructure reproducibility, I destroyed the original environment and recreated the infrastructure using the same Terraform configuration.

| Operation | Result |
|---|---|
| Initial Terraform Destroy | 53 resources destroyed |
| Terraform State Verification | No remaining resources |
| Terraform Rebuild Plan | 53 resources to add |
| Terraform Rebuild Apply | 53 resources added |
| Final Terraform Destroy | 53 resources destroyed |
| Final Terraform State | Empty |

![Terraform Destroy Plan](screenshots/terraform-destroy-plan.png)

![Terraform Destroy Complete](screenshots/terraform-destroy-complete.png)

![Terraform Rebuild Plan](screenshots/terraform-rebuild-plan.png)

![Terraform Rebuild Complete](screenshots/terraform-rebuild-complete.png)

![Final Terraform Destroy](screenshots/terraform-final-destroy.png)

The rebuild demonstrated that the infrastructure could be recreated from scratch using Terraform without manually provisioning resources through the AWS Console.

The rebuild test focused on infrastructure reproducibility. Application redeployment and data re-import were not repeated because they had already been successfully validated in the original environment.

### Final Cost and Resource Cleanup

After completing the capstone validation, I removed all Terraform-managed resources and checked the AWS Console for remaining capstone resources.

The final Terraform state was empty.

![Final Billing Dashboard](week-12-billing-screenshot.png)

## 11. Key Takeaways

- Terraform helps create reproducible cloud infrastructure.
- Public and private subnets provide network separation.
- ECS Fargate allows containerized applications to run without managing EC2 servers.
- Data validation helps prevent database import and application errors.
- Selecting only necessary columns reduces unnecessary data storage and exposure.
- Primary keys maintain record uniqueness.
- Secrets Manager helps avoid hardcoding sensitive credentials.
- GitHub Actions and OIDC support secure automated deployment.
- Application Load Balancers distribute traffic and monitor application health.
- IAM task roles help enforce least-privilege access to AWS resources.
- CloudWatch and SNS provide monitoring and automated notifications.
- RDS snapshots support database backup and disaster recovery.
- Reviewing Terraform plans helps prevent unintended resource replacement.
- ECS standalone tasks are useful for database initialization, data import, and validation.
