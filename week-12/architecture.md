# Week 12 — PropertyLite Capstone Architecture

## Objective

The goal of this capstone project is to combine the AWS services and skills from Weeks 1–11 into a single production-style deployment of PropertyLite.

The existing Flask application will be reused, with its data source changed from a local CSV file to Amazon RDS MySQL.

## Service Consolidation

| Week | Previous Services and Skills | Capstone Plan |
|---|---|---|
| 1 | IAM, MFA, AWS CLI | Reuse account security settings and apply least-privilege permissions. |
| 2 | Amazon S3 | Reuse S3 as temporary private storage for sanitized data during RDS import. |
| 3 | EC2, EBS | Replace EC2 application hosting with ECS Fargate. |
| 4 | RDS, DynamoDB, S3 | Use RDS MySQL as the application database. |
| 5 | VPC, Subnets, NAT Gateway | Consolidate into the final network environment. |
| 6 | ALB, Auto Scaling Group | Reuse the ALB pattern and replace EC2 ASG with ECS. |
| 7 | API Gateway, Lambda, DynamoDB, SQS, DLQ | Not required for the final ECS-based architecture. |
| 8 | Terraform | Use Terraform to manage the infrastructure. |
| 9 | Docker, ECR, ECS Fargate | Reuse the containerized PropertyLite application. |
| 10 | GitHub Actions, OIDC | Automate application deployment. |
| 11 | CloudWatch, SNS | Monitor the final ECS service and send alerts. |

## Final Architecture

The application will be deployed in the us-east-1 region using a VPC with two public subnets and two private subnets across two Availability Zones.

- An Application Load Balancer will receive incoming API requests.
- ECS Fargate tasks will run PropertyLite in private subnets without public IP addresses.
- Amazon ECR will store Docker images.
- Amazon RDS MySQL will store property data.
- A NAT Gateway will provide outbound internet access for private subnets.
- GitHub Actions will deploy application updates using OIDC authentication.
- CloudWatch and SNS will provide monitoring and alert notifications.
- Terraform will define and manage the infrastructure.
- Two ECS Fargate tasks will run the PropertyLite API.
- AWS Secrets Manager will securely manage RDS database credentials.
- A private S3 bucket will temporarily store sanitized data for RDS import.

### Architecture Diagram

![PropertyLite Capstone Architecture](Architecture%20Diagram.png)

## Advanced Features

### 1. Secrets Management

AWS Secrets Manager will securely manage database credentials. ECS will retrieve the required credentials when starting the application.

### 2. Backup and Restore Drill

An RDS snapshot will be created to test database recovery. The recovery time and restored data will be verified.

**Implementation Note:** The completed restore drill verified database connectivity and record count consistency. Deliberate row deletion or corruption was not performed. Detailed results are documented in [advanced-tasks.md](advanced-tasks.md).

## Security and Cost Considerations

The application and database will be placed in private subnets. Security groups will restrict access between the ALB, ECS tasks, and RDS database.

IAM roles will follow least-privilege principles.

A single NAT Gateway will be used to reduce costs, although it introduces an Availability Zone dependency.

All temporary resources will be reviewed and removed after testing.

## Expected Outcome

The final infrastructure should be reproducible using Terraform. PropertyLite should retrieve data from RDS, support automated application deployments, and provide monitoring, secure credential management, and tested database recovery.