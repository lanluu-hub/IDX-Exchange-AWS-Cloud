# PropertyLite — Production Architecture Design

**Project:** IDX Exchange AWS Cloud Engineer Capstone  
**Author:** Lan Luu  
**Region:** us-east-1  
**Version:** 1.0  
**Status:** Proposed

### 1. Objective

The capstone consolidates infrastructure developed throughout Weeks 1–11 into a secure, resilient, cost-conscious, and reproducible AWS deployment of PropertyLite. The existing Flask API contract will be preserved while replacing local CSV storage with a managed database.

### 2. Infrastructure Design

| Component          | Selected Configuration                                                                                       |
| ------------------ | ------------------------------------------------------------------------------------------------------------ |
| Networking         | Custom VPC, two Availability Zones, two public and two private subnets, Internet Gateway, single NAT Gateway |
| Load balancing     | Internet-facing ALB with `/health` health checks and two target groups                                       |
| Compute            | ECS Fargate, two tasks, 256 CPU units and 512 MB memory per task                                             |
| Container registry | Amazon ECR                                                                                                   |
| Database           | Amazon DynamoDB, on-demand capacity, `L_ListingID` partition key                                             |
| Security           | Least-privilege IAM roles, security groups, GitHub OIDC                                                      |
| CI/CD              | GitHub Actions triggered by pushes to `main`                                                                 |
| Observability      | CloudWatch metrics, logs, dashboard, alarms, and SNS notifications                                           |
| Provisioning       | Terraform                                                                                                    |

### 3. Architecture Consolidation

| Previous Work                         | Capstone Integration                                  |
| ------------------------------------- | ----------------------------------------------------- |
| Weeks 1–2: Account security and IAM   | Retain security controls and least-privilege policies |
| Week 3: EC2 deployment                | Replace with ECS Fargate                              |
| Week 4: S3, RDS, DynamoDB             | Adopt DynamoDB; exclude standalone S3 and RDS         |
| Week 5: VPC networking                | Reuse public/private subnet architecture              |
| Week 6: ALB and ASG                   | Retain ALB; replace ASG with ECS service scheduling   |
| Week 7: Lambda, API Gateway, SQS, SNS | Consolidate API into ECS; retain SNS notifications    |
| Week 8: Terraform                     | Consolidate infrastructure into `week-12/`            |
| Week 9: ECR and ECS                   | Extend to private, multi-AZ deployment                |
| Week 10: CI/CD                        | Adapt OIDC pipeline for blue/green deployment         |
| Week 11: Observability                | Integrate monitoring with the final environment       |

### 4. Security and Data Governance

ECS tasks will operate in private subnets without public IP addresses. Application traffic will be accepted only from the ALB security group. DynamoDB access will use a dedicated, least-privilege ECS task role without static credentials. Property data will be sanitized locally, assigned synthetic listing identifiers, and validated before import.

### 5. Operational Maturity

- **Blue/green deployment:** Validate new application revisions before production traffic cutover and demonstrate rollback following an unsuccessful deployment.
- **Disaster recovery:** Simulate an AZ-level compute disruption, verify service continuity and task recovery, and document measured recovery time and data-loss observations against defined RTO and RPO targets.

### 6. Cost Management and Limitations

The architecture uses right-sized Fargate tasks, configurable task counts, on-demand DynamoDB capacity, and a single NAT Gateway. The NAT Gateway represents an accepted availability trade-off for the training environment. All billable infrastructure will be reviewed and removed after validation.

### 7. Acceptance Criteria

The capstone is complete when the infrastructure can be provisioned and destroyed through Terraform, all API endpoints return expected results, CI/CD deploys application revisions successfully, monitoring generates actionable alerts, and both operational maturity exercises are demonstrated and documented.
