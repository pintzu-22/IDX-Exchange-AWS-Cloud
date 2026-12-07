# Week 11 — Well-Architected Review

## Objective

The purpose of this review is to evaluate my current PropertyLite AWS architecture based on the six pillars of the AWS Well-Architected Framework, identify gaps, and suggest future improvements.

## Scoring Criteria

- 1/5 — Not implemented
- 2/5 — Partially implemented
- 3/5 — Basic implementation with room for improvement
- 4/5 — Well implemented but still has some gaps
- 5/5 — Fully implemented and tested

---

## 1. Operational Excellence — 4/5

**Current Implementation:**

- Used Terraform to create and manage AWS infrastructure.
- Used GitHub Actions to automate application deployment.
- Configured CloudWatch dashboards and alarms.
- Successfully received SNS email notifications during CPU stress testing.

**Gap:** CloudWatch and SNS resources are still created manually using AWS CLI.

**Proposed Fix:** Include CloudWatch and SNS configurations in Terraform to automate the monitoring setup.

---

## 2. Security — 4/5

**Current Implementation:**

- Configured IAM policies following the least-privilege principle.
- Enabled MFA for account security.
- Used GitHub Actions with OIDC for AWS authentication.
- Restricted ECS security group access to my own IP address.

**Gap:** The ECS task is deployed in a public subnet with a public IP address.

**Proposed Fix:** For a production environment, deploy ECS tasks in private subnets and use an Application Load Balancer to handle external requests.

---

## 3. Reliability — 3/5

**Current Implementation:**

- Tested EC2 Auto Scaling and instance replacement in Week 6.
- Used SQS and a Dead Letter Queue to handle failed messages in Week 7.
- Successfully deployed the PropertyLite API using ECS Fargate.

**Gap:** The current ECS service runs only one task. If the task fails, the application may become temporarily unavailable.

**Proposed Fix:** Deploy multiple ECS tasks across different Availability Zones with a load balancer.

---

## 4. Performance Efficiency — 3/5

**Current Implementation:**

- Configured ECS Fargate with 0.25 vCPU and 512 MB of memory.
- Monitored CPU utilization using CloudWatch.
- Performed HTTP stress testing with 20 and 40 concurrent workers.

The initial tests reached approximately 52% CPU utilization. After increasing the number of workers to 40, CPU utilization exceeded 90% and successfully triggered the CloudWatch alarm.

**Gap:** The ECS service has a fixed task count and does not automatically scale when CPU utilization increases.

**Proposed Fix:** Configure ECS Service Auto Scaling based on CPU utilization to handle changes in workload.

---

## 5. Cost Optimization — 4/5

**Current Implementation:**

- Disabled the unnecessary NAT Gateway in Week 11.
- Reduced the planned Terraform resource count from 25 to 23.
- Reviewed AWS spending using Cost Explorer.
- Checked AWS Trusted Advisor recommendations.
- Removed AWS resources after completing the labs.

Cost Explorer displayed a total cost of $0.00 for the last seven days. Recent usage may not yet have been reflected in the billing data. The specific EC2 low-utilization check was unavailable in Trusted Advisor.

**Gap:** Automated budget alerts have not been verified for the current project.

**Proposed Fix:** Configure AWS Budgets with email notifications to monitor spending and avoid unexpected charges.

---

## 6. Sustainability — 3/5

**Current Implementation:**

- Removed unused AWS resources after each lab.
- Avoided unnecessary infrastructure deployment.
- Used CloudWatch to monitor CPU utilization.

**Gap:** Resource sizes have not been evaluated using long-term CPU and memory utilization data.

**Proposed Fix:** Regularly review resource utilization and right-size AWS resources based on actual workload requirements.

---

## Overall Assessment

| Pillar | Score |
|---|---|
| Operational Excellence | 4/5 |
| Security | 4/5 |
| Reliability | 3/5 |
| Performance Efficiency | 3/5 |
| Cost Optimization | 4/5 |
| Sustainability | 3/5 |
| **Total** | **21/30** |

## Conclusion

Through Weeks 0–11, I gained hands-on experience in AWS infrastructure deployment, security, automation, monitoring, and cost optimization.

The current PropertyLite architecture provides a foundation for cloud application deployment. However, there are still opportunities to improve reliability, security, automatic scaling, and resource efficiency.
