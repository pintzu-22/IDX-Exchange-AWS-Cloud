# Week 11 — Observability, Well-Architected & Cost Optimization

## Objective

This week focused on monitoring AWS resources, configuring automated alerts and analyzing infrastructure costs.

---

## Pre-Lab — Rebuild ECS Infrastructure

Since the ECS infrastructure from Week 10 had been removed, I reused the Terraform configuration from Week 9 to create a new deployment in the `week-11` directory.

### Infrastructure Improvements

- Created an independent Terraform configuration.
- Disabled the unnecessary NAT Gateway.
- Used Terraform variables for the public IP address and ECR image URI.
- Corrected the container port mapping configuration.
- Rebuilt and pushed the PropertyLite Docker image to Amazon ECR.
- Deployed the ECS Fargate service using Terraform.

### Deployment Results

| Configuration | Week 9 | Week 11 |
|---|---|---|
| Terraform Resources | 25 | 23 |
| NAT Gateway | Enabled | Disabled |
| ECS CPU | 256 | 256 |
| ECS Memory | 512 MB | 512 MB |
| Desired Task Count | 1 | 1 |

Removing the NAT Gateway reduced unnecessary infrastructure costs because the ECS task was deployed in a public subnet with a public IP address.

The ECS service successfully reached the following state:

- Running Tasks: 1
- Desired Tasks: 1
- Service Status: ACTIVE

The PropertyLite API was verified using the `/health` endpoint.

```json
{"status":"ok","version":"1.1"}
```

---

## Lab 11.1 — Dashboard and Alarm via CLI

### Step 1 — Create a CloudWatch Dashboard

I created a `dashboard.json` file to monitor ECS CPU utilization.

The dashboard used the following configuration:

| Setting | Value |
|---|---|
| Dashboard Name | training-dashboard |
| Namespace | AWS/ECS |
| Metric | CPUUtilization |
| Cluster | training-cluster |
| Service | property-api-service |
| Period | 60 seconds |
| Statistic | Average |

I created the dashboard using AWS CLI:

```bash
aws cloudwatch put-dashboard \
  --dashboard-name training-dashboard \
  --dashboard-body file://dashboard.json \
  --region us-east-1
```

The dashboard successfully displayed ECS CPU utilization metrics.

### Step 2 — Configure SNS Email Notifications

I created an SNS topic named `training-alerts` and subscribed my email address to receive CloudWatch alarm notifications.

I confirmed the subscription through the confirmation email sent by AWS.

### Step 3 — Create a CPU Alarm

I created a CloudWatch alarm with the following settings:

| Setting | Value |
|---|---|
| Alarm Name | high-cpu-property-api |
| Metric | CPUUtilization |
| Threshold | 70% |
| Evaluation Periods | 2 |
| Period | 60 seconds |
| Alarm Action | SNS Email Notification |

The alarm was configured to trigger when average CPU utilization exceeded 70% for two consecutive one-minute periods.

The initial alarm state was `OK`, with CPU utilization around 0.04%.

### Step 4 — Perform a Stress Test

Since ECS Fargate does not provide direct SSH access like EC2, I created a Python script named `stress_test.py` to generate concurrent HTTP requests to the PropertyLite API.

The initial test used 20 concurrent workers for 300 seconds.

**Initial Stress Test Results:**

- Successful requests: 17,411
- Failed requests: 10
- Success rate: 99.94%
- Observed CPU peak during the 20-worker testing: approximately 52.32%

The CPU utilization did not reach the required 70% threshold.

I increased the number of concurrent workers from 20 to 40 and repeated the stress test.

**Final Alarm Verification:**

- First CPU datapoint: 93.33%
- Second CPU datapoint: 90.20%
- Alarm threshold: 70%
- Alarm state: ALARM
- SNS email notification: Successfully received

After the stress test ended, CPU utilization returned to its normal level.

This confirmed that CloudWatch successfully detected high CPU utilization and triggered an automated email notification through SNS.

![CPU Stress Test](screenshots/lab11.1-cpu-stress-test.png)

---

## Lab 11.2 — Cost Explorer and Rightsizing Check

### Cost Explorer

Reviewed AWS spending from December 1 to December 7, 2026, grouped by service with daily granularity.

| Service | Reported Cost |
|---|---:|
| Amazon S3 | $0.0000000416 |
| Amazon ECS | $0.00 |
| Amazon VPC | $0.00 |
| Amazon SNS | $0.00 |
| Amazon SQS | $0.00 |
| Amazon ECR | -$0.0000000007 |
| Data Transfer | -$0.0000000416 |
| **Total Cost** | **Approximately $0.00** |

No significant cost-driving services were identified during the selected period. AWS resources were regularly cleaned up after lab completion to minimize unnecessary charges.

### Trusted Advisor — Rightsizing Check

Reviewed the available AWS Trusted Advisor recommendations.

| Check | Result |
|---|---|
| Action recommended | 0 |
| Investigation recommended | 0 |
| Low Utilization Amazon EC2 Instances | Not available |

No actionable recommendations were identified in the available checks. However, the specific EC2 low-utilization check was not available in the current account, so EC2 rightsizing could not be independently verified through Trusted Advisor.

### Cost Optimization Recommendations

- Continue removing unused AWS resources after testing.
- Monitor AWS spending regularly using Cost Explorer.
- Configure AWS Budgets with email notifications.
- Review resource utilization before selecting production resource sizes.

---

## Debug and Troubleshooting

### Issue 1 — Docker Image Tag Error

**Issue:** Docker attempted to push the image to a repository named `property-apiatest`.

**Root Cause:** Zsh interpreted part of the variable expression as a modifier.

**Fix:** I used curly braces to explicitly separate the variable name from the image tag.

```bash
docker tag property-api:latest "${ECR_URI}:latest"
docker push "${ECR_URI}:latest"
```

### Issue 2 — Docker Push Network Error

**Issue:** The Docker image upload failed with a `use of closed network connection` error.

**Fix:** I retried the Docker push command. Previously uploaded layers were reused, and the image was successfully uploaded.

### Issue 3 — CPU Alarm Not Triggered

**Issue:** The initial stress test did not reach the 70% CPU threshold.

**Root Cause:** The `/health` endpoint required relatively little CPU processing, and the initial workload was insufficient.

**Fix:** I increased the number of concurrent workers from 20 to 40.

CPU utilization exceeded 90%, successfully triggering the CloudWatch alarm and SNS email notification.

### Debug Lab 11.3 — Dashboard Shows No Data

I did not encounter this issue during the lab. The CloudWatch dashboard successfully displayed ECS CPU utilization metrics.

No corrective action was required.

---

## Resource Cleanup

The following resources are scheduled for removal after completing the lab:

- ECS Fargate service and cluster
- VPC and associated networking resources
- ECS task execution IAM role
- ECR repository and Docker images
- CloudWatch dashboard
- CloudWatch alarm
- SNS topic and email subscription

Terraform manages the infrastructure resources, while the ECR, CloudWatch, and SNS resources require separate cleanup using AWS CLI.
