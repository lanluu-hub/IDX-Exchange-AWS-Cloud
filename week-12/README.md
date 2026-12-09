# Week 12 — PropertyLite AWS Cloud Engineering Capstone

**Author:** Lan Luu  
**Program:** IDX Exchange AWS Cloud Engineer Internship  
**Region:** `us-east-1`  
**Infrastructure as Code:** Terraform  
**Status:** Implemented — final reproducibility validation pending

## 1. Project Overview

PropertyLite is a lightweight Flask REST API providing access to sanitized real estate property records.

This capstone consolidates the infrastructure, automation, security, and operational practices developed throughout the 12-week AWS Cloud Engineer Internship into a unified, production-style AWS environment.

The application was migrated from local CSV storage to Amazon DynamoDB and deployed using containerized, multi-AZ infrastructure with automated application delivery, centralized monitoring, and documented recovery procedures.

### Key Achievements

- Provisioned a custom multi-AZ VPC using Terraform.
- Deployed containerized applications on ECS Fargate in private subnets.
- Migrated 55,212 sanitized property records to DynamoDB.
- Implemented least-privilege IAM roles and network security controls.
- Automated application deployment through GitHub Actions and AWS OIDC.
- Implemented native ECS blue/green deployments.
- Configured CloudWatch monitoring and SNS notifications.
- Demonstrated automatic task recovery and controlled AZ evacuation.

## 2. Architecture

![PropertyLite Architecture](architecture-diagram.png)

For architecture decisions and consolidation of previous internship labs, see [Architecture Design](architecture.md).

| Component           | Configuration                             |
| ------------------- | ----------------------------------------- |
| Region              | us-east-1                                 |
| VPC                 | 10.1.0.0/16                               |
| Availability Zones  | us-east-1a, us-east-1b                    |
| Public subnets      | 10.1.1.0/24, 10.1.2.0/24                  |
| Private subnets     | 10.1.101.0/24, 10.1.102.0/24              |
| Internet Gateway    | One                                       |
| NAT Gateway         | Single NAT Gateway                        |
| VPC endpoint        | DynamoDB Gateway Endpoint                 |
| Load balancer       | Internet-facing Application Load Balancer |
| Compute             | ECS Fargate                               |
| Desired task count  | 2                                         |
| Task resources      | 256 CPU units, 512 MiB memory             |
| Container registry  | Amazon ECR                                |
| Database            | Amazon DynamoDB                           |
| Deployment strategy | Native ECS blue/green                     |
| CI/CD               | GitHub Actions with AWS OIDC              |
| Monitoring          | CloudWatch and SNS                        |

### Application Request Flow

```text
Client
  |
  v
Application Load Balancer
  |
  v
Active Blue/Green Target Group
  |
  v
ECS Fargate Tasks (Private Subnets)
  |
  v
DynamoDB Gateway Endpoint
  |
  v
Amazon DynamoDB
```

ECS tasks use the NAT Gateway for outbound communication with services such as ECR and CloudWatch Logs. DynamoDB traffic uses the Gateway Endpoint without traversing the NAT Gateway.

## 3. Technology Stack

| Category         | Technologies                        |
| ---------------- | ----------------------------------- |
| Application      | Python, Flask, Boto3, Gunicorn      |
| Containerization | Docker, Amazon ECR                  |
| Compute          | Amazon ECS Fargate                  |
| Networking       | VPC, ALB, NAT Gateway, VPC Endpoint |
| Database         | Amazon DynamoDB                     |
| Security         | AWS IAM, Security Groups, OIDC      |
| Automation       | Terraform, GitHub Actions, AWS CLI  |
| Observability    | Amazon CloudWatch, Amazon SNS       |
| Development      | Windows, WSL2 Ubuntu, VS Code       |

## 4. Repository Structure

```text
IDX-Exchange-AWS-Cloud/
├── .github/
│   └── workflows/
│       ├── deploy.yml
│       └── oidc-smoke-test.yml
├── propertylite/
│   ├── app.py
│   ├── Dockerfile
│   ├── .dockerignore
│   └── requirements.txt
└── week-12/
    ├── README.md
    ├── architecture.md
    ├── architecture-diagram.png
    ├── terraform/
    │   ├── versions.tf
    │   ├── providers.tf
    │   ├── variables.tf
    │   ├── locals.tf
    │   ├── networking.tf
    │   ├── dynamodb.tf
    │   ├── iam.tf
    │   ├── security.tf
    │   ├── ecr.tf
    │   ├── alb.tf
    │   ├── ecs.tf
    │   ├── cicd.tf
    │   ├── observability.tf
    │   ├── outputs.tf
    │   └── terraform.tfvars.example
    ├── scripts/
    │   ├── sanitize.sql
    │   ├── export.sql
    │   ├── import_dynamodb.py
    │   └── requirements.txt
    ├── runbooks/
    │   ├── blue-green-deployment.md
    │   └── disaster-recovery.md
    └── evidence/
```

Terraform state, environment-specific configuration, credentials, and the full property dataset are excluded from version control.

## 5. Data Preparation and Database Design

The original property dataset was imported into an isolated local MySQL container and sanitized using an allowlist-based approach.

### Data Preparation Pipeline

```text
Original SQL Dump
        |
        v
Isolated MySQL Container
        |
        v
Allowlist-Based Sanitization
        |
        v
Synthetic Listing Identifiers
        |
        v
Validated JSONL Export
        |
        v
Amazon DynamoDB
```

### Dataset Summary

| Metric                          |  Value |
| ------------------------------- | -----: |
| Original records                | 55,212 |
| Original attributes             |    126 |
| Retained application attributes |      7 |
| Sanitized records               | 55,212 |
| Unique synthetic identifiers    | 55,212 |
| Records without a city          |     89 |
| Expected city-index records     | 55,123 |

Synthetic listing identifiers range from `R100001` to `R155212`, preserving the identifier convention established in Week 4.

Retained attributes:

- `L_ListingID`
- `L_City`
- `L_Keyword2`
- `LM_Dec_3`
- `LM_Int2_3`
- `L_SystemPrice`
- `L_Status`

Direct identifying information, including street addresses, agent contact information, coordinates, and parcel identifiers, was excluded.

The sanitized dataset remains outside the repository and is verified using a SHA-256 checksum before import. Sanitization reduces disclosure risks but does not guarantee complete anonymization. Dataset usage remains subject to applicable licensing and authorization requirements.

### DynamoDB Configuration

| Configuration          | Value           |
| ---------------------- | --------------- |
| Table                  | Properties      |
| Partition key          | L_ListingID     |
| Capacity mode          | On-demand       |
| Encryption at rest     | Enabled         |
| Point-in-time recovery | Enabled         |
| Global secondary index | city-index      |
| GSI partition key      | city_normalized |
| GSI sort key           | L_ListingID     |
| GSI projection         | ALL             |

The application uses `GetItem` for individual properties, `Query` for city searches, and bounded `Scan` operations for general property listings.

Records without a valid city remain accessible through the base table but are excluded from the secondary index.

## 6. API Endpoints

| Method | Endpoint                      | Description                     |
| ------ | ----------------------------- | ------------------------------- |
| GET    | `/health`                     | Application health and version  |
| GET    | `/properties`                 | Retrieve up to 50 properties    |
| GET    | `/properties?city=Sacramento` | Case-insensitive city search    |
| GET    | `/properties/<listing_id>`    | Retrieve an individual property |

Example health response from the validated deployment:

```json
{
  "status": "ok",
  "version": "1.3"
}
```

The application preserves the original seven-field JSON response structure and string-based attribute types.

Nonexistent listing identifiers return HTTP 404. Unfiltered DynamoDB scans do not guarantee listing order.

## 7. Infrastructure Deployment

### Prerequisites

- Configured AWS CLI credentials with infrastructure provisioning permissions.
- Terraform and Docker.
- Python and a virtual environment.
- Git and jq.
- Access to the authorized sanitized JSONL dataset.
- Existing GitHub Actions OIDC provider and `github-actions-deploy-role` in AWS IAM.
- GitHub repository variable `AWS_DEPLOY_ROLE_ARN` containing the deployment role ARN.

The OIDC provider and original deployment role were established during Week 10 and remain external prerequisites. Week 12 Terraform manages the capstone-specific deployment policy.

### Step 1 — Initialize Terraform

Run from the repository root:

```bash
git switch main
git pull --ff-only origin main

cp week-12/terraform/terraform.tfvars.example \
   week-12/terraform/terraform.tfvars

terraform -chdir=week-12/terraform init
terraform -chdir=week-12/terraform validate
```

Configure `terraform.tfvars` with the appropriate alert email and full Git commit SHA.

```bash
git rev-parse HEAD
```

Example configuration:

```hcl
image_tag   = "REPLACE_WITH_FULL_GIT_COMMIT_SHA"
alert_email = "YOUR_EMAIL@example.com"
```

The image tag must match the image published during bootstrapping.

### Step 2 — Bootstrap ECR

The ECR repository must exist before ECS can launch the application image.

```bash
terraform -chdir=week-12/terraform plan \
  -target=aws_ecr_repository.property_api \
  -out=bootstrap.tfplan

terraform -chdir=week-12/terraform apply bootstrap.tfplan
```

Targeted provisioning is used only for the initial image bootstrap. The complete infrastructure is provisioned afterward.

### Step 3 — Build and Publish the Initial Image

```bash
export AWS_REGION=us-east-1

IMAGE_TAG=$(git rev-parse HEAD)

ECR_URI=$(terraform -chdir=week-12/terraform \
  output -raw ecr_repository_url)

ECR_REGISTRY="${ECR_URI%%/*}"
IMAGE_URI="${ECR_URI}:${IMAGE_TAG}"
```

Authenticate Docker:

```bash
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login \
      --username AWS \
      --password-stdin "$ECR_REGISTRY"
```

Build and publish:

```bash
docker build \
  --platform linux/amd64 \
  -t "$IMAGE_URI" \
  propertylite/

docker push "$IMAGE_URI"
```

Because ECR tags are immutable, reuse an existing image if the same commit SHA has already been published.

Manual image publication is reserved for initial infrastructure bootstrapping. Subsequent application releases are managed by GitHub Actions.

### Step 4 — Provision the Complete Infrastructure

```bash
terraform -chdir=week-12/terraform plan \
  -out=capstone.tfplan

terraform -chdir=week-12/terraform show \
  -no-color capstone.tfplan

terraform -chdir=week-12/terraform apply capstone.tfplan
```

Review the plan before applying changes.

Confirm the SNS email subscription after provisioning.

### Step 5 — Import the Sanitized Dataset

Create and activate the Python environment if necessary:

```bash
python3 -m venv .venv
source .venv/bin/activate

python -m pip install \
  -r week-12/scripts/requirements.txt
```

Verify dataset integrity:

```bash
(
  cd ~/propertylite-data/sanitized
  sha256sum -c properties.jsonl.sha256
)
```

Perform a dry run:

```bash
python week-12/scripts/import_dynamodb.py \
  --file ~/propertylite-data/sanitized/properties.jsonl
```

Import the dataset:

```bash
python week-12/scripts/import_dynamodb.py \
  --file ~/propertylite-data/sanitized/properties.jsonl \
  --table Properties \
  --region us-east-1 \
  --execute
```

Existing records with matching primary keys are overwritten during import.

### Step 6 — Validate the Application

```bash
APP_URL=$(terraform -chdir=week-12/terraform \
  output -raw application_url)

curl -fsS "$APP_URL/health" | jq

curl -fsS "$APP_URL/properties" | jq length

curl -fsS "$APP_URL/properties?city=Sacramento" | jq

curl -fsS "$APP_URL/properties/R100001" | jq

curl -s -o /dev/null -w "%{http_code}\n" \
  "$APP_URL/properties/R999999"
```

Expected results:

- Healthy application response.
- Up to 50 property records.
- Successful city-based filtering.
- Successful individual property retrieval.
- HTTP 404 for nonexistent properties.

Verify that two ECS tasks are running across separate Availability Zones and that the active ALB target group is healthy.

## 8. Continuous Integration and Deployment

GitHub Actions automates application releases when relevant changes are pushed to `main`.

```text
Push to main
     |
     v
GitHub Actions
     |
     v
AWS Authentication via OIDC
     |
     v
Build Docker Image
     |
     v
Push Immutable Git SHA Image to ECR
     |
     v
Register ECS Task Definition
     |
     v
ECS Blue/Green Deployment
     |
     v
Validate Deployment
```

No long-lived AWS access keys are stored in GitHub.

The workflow is defined in [deploy.yml](../.github/workflows/deploy.yml).

### Infrastructure and Deployment Ownership

Terraform manages infrastructure resources and the initial ECS task definition. GitHub Actions manages subsequent application revisions.

The ECS service ignores task definition changes in Terraform to prevent infrastructure operations from reverting application releases.

Changes to task definition infrastructure settings require deliberate coordination with the deployment pipeline.

ECS manages production listener traffic weights during blue/green deployments. Terraform ignores changes to the production listener rule action to avoid reverting traffic cutovers.

## 9. Security Architecture

### IAM Roles

| Role                           | Responsibility                                   |
| ------------------------------ | ------------------------------------------------ |
| ECS execution role             | Retrieve ECR images and publish CloudWatch logs  |
| ECS application task role      | Read property records from DynamoDB              |
| ECS infrastructure role        | Manage ALB routing during blue/green deployments |
| GitHub Actions deployment role | Publish images and deploy ECS revisions          |

The application task role permits only the required DynamoDB read operations. Database modification and deletion permissions are not granted.

### Network Security

| Security Group | Direction | Port | Source or Destination |
| -------------- | --------- | ---: | --------------------- |
| ALB            | Inbound   |   80 | 0.0.0.0/0             |
| ALB            | Outbound  | 8080 | ECS security group    |
| ECS            | Inbound   | 8080 | ALB security group    |
| ECS            | Outbound  |  443 | IPv4 destinations     |

ECS tasks run in private subnets without public IP addresses.

The current training deployment uses public HTTP access. Access should be restricted to authorized clients when using licensed property data. HTTPS, authentication, and appropriate authorization controls would be required before a real production release.

### Container Security

- Non-root application runtime.
- Allowlist-based Docker build context.
- No embedded property dataset or AWS credentials.
- Immutable Git SHA image tags.
- ECR vulnerability scanning.
- ECR image lifecycle policies.

The initial image scan reported:

| Severity |   Findings |
| -------- | ---------: |
| Critical | 0 reported |
| High     |         15 |
| Medium   |         11 |
| Low      |          3 |
| Total    |         29 |

These findings represent the initial scanned image, not a security certification of subsequent releases.

Comprehensive CVE remediation remains outside the capstone scope. Dependency updates, rescanning, and vulnerability-based deployment gates are recommended before production use.

## 10. Observability

The final environment includes:

- CloudWatch application logs with seven-day retention.
- ECS CPU and memory utilization metrics.
- ALB request counts, target health, and HTTP 5xx metrics.
- A consolidated CloudWatch dashboard.
- An ECS CPU utilization alarm.
- SNS email notifications.

The CPU alarm uses a 70% threshold over two consecutive one-minute evaluation periods.

Metric collection and notification delivery were validated separately. Notification delivery was tested using a manually triggered alarm state.

Supporting evidence:

- [CloudWatch dashboard](evidence/cloudwatch-dashboard.png)
- [Alarm history](evidence/cloudwatch-alarm-history.txt)
- [SNS notification](evidence/sns-alarm-notification.png)

## 11. Advanced Architecture Exercises

### Blue/Green Deployment

Native ECS blue/green deployment uses two ALB target groups and a five-minute bake period.

New application revisions are deployed into the inactive target group, validated through health checks, and promoted to production before the previous revision is removed.

| Measurement                      | Result               |
| -------------------------------- | -------------------- |
| Previous application version     | 1.2                  |
| New application version          | 1.3                  |
| GitHub Actions result            | Successful           |
| ECS deployment result            | SUCCESSFUL           |
| Previous target group            | Blue                 |
| New target group                 | Green                |
| Deployment duration              | 7 minutes 13 seconds |
| Application health after cutover | OK                   |

Rollback procedures are documented but were not exercised through an intentional failed deployment.

See [Blue/Green Deployment Runbook](runbooks/blue-green-deployment.md).

### Disaster Recovery

Two recovery exercises were conducted:

1. Automatic replacement of a stopped ECS task.
2. Controlled evacuation of one Availability Zone, followed by restoration of multi-AZ placement.

| Metric                                  | Task Recovery | Controlled AZ Evacuation |
| --------------------------------------- | ------------- | ------------------------ |
| Capacity recovery / evacuation duration | 151 seconds   | 523 seconds              |
| Observed availability                   | 100%          | 100%                     |
| Failed requests                         | 0             | 0                        |
| Observed downtime                       | 0 seconds     | 0 seconds                |
| Sampled data integrity                  | Passed        | Passed                   |

All 1,449 HTTP requests recorded during the controlled evacuation and restoration monitoring period returned HTTP 200.

Restoring the original multi-AZ distribution required a forced ECS deployment.

The exercises demonstrated automatic task recovery and controlled single-AZ operation. They did not establish automatic failover during a complete AZ outage or a guaranteed recovery point objective.

See [Disaster Recovery Runbook](runbooks/disaster-recovery.md).

## 12. Cost Management

The architecture balances operational maturity with training costs through:

- A single NAT Gateway.
- Right-sized Fargate tasks.
- Configurable desired task count.
- DynamoDB on-demand capacity.
- A DynamoDB Gateway Endpoint.
- ECR image lifecycle policies.
- Short CloudWatch log retention.
- Infrastructure teardown after validation.

Primary billable components include NAT Gateway usage, public IPv4 addresses, ALB usage, Fargate compute, DynamoDB storage and requests, point-in-time recovery, ECR storage, and CloudWatch usage.

Blue/green deployments temporarily increase compute consumption while both application revisions are running.

Final Cost Explorer review remains pending billing data availability.

## 13. Infrastructure Teardown

**Warning:** Teardown deletes the DynamoDB table, ECR repository and images, ECS infrastructure, monitoring resources, and other resources managed by the Week 12 Terraform state.

Before proceeding, retain:

- The sanitized JSONL dataset and checksum.
- Committed application source code.
- Terraform configuration.
- Deployment and recovery evidence.
- Required local Terraform variable values.

Review the destruction plan:

```bash
terraform -chdir=week-12/terraform plan \
  -destroy \
  -out=destroy.tfplan
```

Execute only after reviewing the plan:

```bash
terraform -chdir=week-12/terraform apply destroy.tfplan
```

Verify remaining managed resources:

```bash
terraform -chdir=week-12/terraform state list
```

The existing GitHub OIDC provider and original deployment role are external prerequisites and are not removed by Week 12 teardown.

Do not manually delete unrelated resources or previous internship infrastructure.

## 14. Engineering Decisions and Limitations

| Decision or Limitation           | Rationale                                                                        |
| -------------------------------- | -------------------------------------------------------------------------------- |
| DynamoDB instead of RDS          | Managed storage and straightforward property lookup patterns                     |
| Single NAT Gateway               | Lower training costs at the expense of AZ-level outbound connectivity resilience |
| Two Fargate tasks                | Multi-AZ availability with limited compute expenditure                           |
| Immutable image tags             | Deployment traceability and rollback support                                     |
| GitHub OIDC                      | Avoid long-lived deployment credentials                                          |
| Native ECS blue/green            | Health-validated application revision replacement                                |
| Local Terraform state            | Simplified individual training environment                                       |
| Public HTTP endpoint             | Training configuration; not suitable for unrestricted production use             |
| Documented image vulnerabilities | Comprehensive remediation deferred beyond capstone scope                         |
| Read-only recovery workload      | Sampled integrity verified; actual RPO not established                           |

## 15. Validation and Deliverables

Implementation evidence is maintained in the [evidence directory](evidence/).

| Deliverable                            | Status                               |
| -------------------------------------- | ------------------------------------ |
| Architecture document and diagram      | Complete                             |
| Consolidated Terraform configuration   | Complete                             |
| DynamoDB migration                     | Complete                             |
| Multi-AZ ECS deployment                | Complete                             |
| Automated CI/CD deployment             | Complete                             |
| Monitoring and notification validation | Complete                             |
| Blue/green deployment exercise         | Complete                             |
| Disaster recovery exercises            | Complete with documented limitations |
| Clean teardown and redeployment        | Pending                              |
| Final cost review and billing evidence | Pending                              |
| Recorded walkthrough                   | Pending                              |
| SAA-C03 practice exam results          | Pending                              |

### Capstone Demonstration

**Recorded Walkthrough:** [Watch the Capstone Demonstration](https://youtu.be/caB7ifmqv4o)

**Duration:** 11 minutes 43 seconds

The demonstration covers:

- Final AWS architecture and infrastructure design
- Terraform infrastructure and reproducibility
- DynamoDB integration and API validation
- GitHub Actions CI/CD with OIDC authentication
- Live ECS blue/green deployment
- Disaster recovery and automated task replacement
- Recovery measurements and architecture limitations
- CloudWatch monitoring and observability

Extended waiting periods were shortened during video
editing for presentation purposes.

## References

- [AWS ECS Documentation](https://docs.aws.amazon.com/ecs/)
- [AWS DynamoDB Documentation](https://docs.aws.amazon.com/dynamodb/)
- [AWS ECR Documentation](https://docs.aws.amazon.com/ecr/)
- [AWS VPC Documentation](https://docs.aws.amazon.com/vpc/)
- [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Docker Build Documentation](https://docs.docker.com/build/)
