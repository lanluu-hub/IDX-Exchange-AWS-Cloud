# Week 12 — PropertyLite AWS Cloud Engineering Capstone

## Overview

This capstone consolidates the infrastructure, automation, security, and operational practices developed throughout the 12-week IDX Exchange AWS Cloud Engineer Internship into a unified, production-style AWS deployment.

PropertyLite is a lightweight Flask REST API that provides access to sanitized real estate property records. The capstone migrates the application from local CSV storage to Amazon DynamoDB and establishes a secure, scalable, and reproducible cloud infrastructure using Terraform.

The project emphasizes infrastructure as code, containerization, least-privilege security, continuous deployment, observability, cost management, and disaster recovery.

**Region:** `us-east-1`  
**Infrastructure as Code:** Terraform  
**Project Status:** In Progress

---

## 1. Architecture

The target architecture consists of a custom VPC spanning two Availability Zones, an internet-facing Application Load Balancer, ECS Fargate tasks operating in private subnets, and DynamoDB as the persistent data store.

### Infrastructure Components

| Component          | Configuration                    |
| ------------------ | -------------------------------- |
| VPC                | `10.1.0.0/16`                    |
| Availability Zones | `us-east-1a`, `us-east-1b`       |
| Public Subnets     | `10.1.1.0/24`, `10.1.2.0/24`     |
| Private Subnets    | `10.1.101.0/24`, `10.1.102.0/24` |
| Internet Gateway   | One                              |
| NAT Gateway        | Single NAT Gateway               |
| VPC Endpoint       | DynamoDB Gateway Endpoint        |
| Load Balancer      | Internet-facing ALB              |
| Compute            | Amazon ECS Fargate               |
| Desired Task Count | 2                                |
| Task Resources     | 256 CPU units, 512 MiB memory    |
| Container Registry | Amazon ECR                       |
| Database           | Amazon DynamoDB                  |
| CI/CD              | GitHub Actions with AWS OIDC     |
| Monitoring         | Amazon CloudWatch and SNS        |
| Provisioning       | Terraform                        |

### Target Request Flow

```text
Internet Client
       |
       v
Application Load Balancer
       |
       v
ECS Fargate Tasks
(Private Subnets)
       |
       v
DynamoDB Gateway Endpoint
       |
       v
Amazon DynamoDB
```

ECS tasks use the NAT Gateway for outbound communication with services such as ECR and CloudWatch Logs.

The DynamoDB Gateway Endpoint allows database traffic to reach DynamoDB without traversing the NAT Gateway.

The architecture uses a single NAT Gateway to reduce training costs. This introduces a shared dependency for outbound internet connectivity and is an acknowledged availability trade-off.

---

## 2. Implementation Progress

| Phase | Description                                 | Status                               |
| ----- | ------------------------------------------- | ------------------------------------ |
| 1     | Environment and repository preparation      | Completed                            |
| 2     | Data sanitization and preparation           | Completed                            |
| 3     | Terraform configuration foundation          | Completed                            |
| 4     | VPC networking                              | Completed                            |
| 5     | DynamoDB and application integration        | Completed                            |
| 6     | IAM and security groups                     | Completed                            |
| 7     | ECR and container image                     | Implemented; security review pending |
| 8     | ALB and ECS Fargate                         | Pending                              |
| 9     | CI/CD pipeline                              | Pending                              |
| 10    | Observability                               | Pending                              |
| 11    | Blue/green deployment and disaster recovery | Pending                              |
| 12    | Final validation and documentation          | Pending                              |

---

## 3. Technology Stack

### Application

- Python
- Flask
- Boto3
- Gunicorn
- Docker

### AWS Services

- Amazon VPC
- Amazon DynamoDB
- Amazon ECR
- Amazon ECS Fargate
- Elastic Load Balancing
- AWS IAM
- Amazon CloudWatch
- Amazon SNS

### Infrastructure and Automation

- Terraform
- AWS CLI
- Git
- GitHub Actions
- OpenID Connect (OIDC)

### Development Environment

- Windows with WSL2 Ubuntu
- Docker Desktop
- Visual Studio Code
- Python virtual environment

---

## 4. Repository Structure

```text
IDX-Exchange-AWS-Cloud/
├── .github/
│   └── workflows/
├── propertylite/
│   ├── .dockerignore
│   ├── Dockerfile
│   ├── app.py
│   └── requirements.txt
└── week-12/
    ├── README.md
    ├── architecture.md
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
    │   ├── outputs.tf
    │   └── terraform.tfvars.example
    ├── scripts/
    │   ├── sanitize.sql
    │   ├── export.sql
    │   ├── import_dynamodb.py
    │   └── requirements.txt
    ├── runbooks/
    └── evidence/
```

Terraform state files, environment-specific configuration, credentials, and property datasets are excluded from version control.

---

## 5. Data Preparation and Governance

The original property dataset was imported into an isolated local MySQL container for sanitization.

An allowlist-based sanitization process was implemented to retain only the attributes required by PropertyLite.

### Sanitization Pipeline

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
Synthetic Listing ID Assignment
       |
       v
Sanitized MySQL Database
       |
       v
JSONL Export and Validation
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

The synthetic listing identifier convention established in Week 4 was retained.

Listing identifiers range from `R100001` to `R155212`.

### Retained Attributes

| Attribute       | Description                  |
| --------------- | ---------------------------- |
| `L_ListingID`   | Synthetic listing identifier |
| `L_City`        | Property city                |
| `L_Keyword2`    | Number of bedrooms           |
| `LM_Dec_3`      | Number of bathrooms          |
| `LM_Int2_3`     | Property square footage      |
| `L_SystemPrice` | Listing price                |
| `L_Status`      | Listing status               |

Direct identifying information, including street addresses, agent contact information, parcel identifiers, coordinates, and property photographs, was excluded.

The sanitized dataset is stored outside the Git repository. Its integrity is verified using a SHA-256 checksum before import.

Sanitization reduces disclosure risks but does not guarantee complete anonymization. Dataset usage remains subject to applicable IDX data licensing and authorization requirements.

---

## 6. Database Architecture

Amazon DynamoDB replaces the original CSV-based storage mechanism.

### Base Table

| Configuration          | Value         |
| ---------------------- | ------------- |
| Table name             | `Properties`  |
| Partition key          | `L_ListingID` |
| Key type               | String        |
| Capacity mode          | On-demand     |
| Encryption at rest     | Enabled       |
| Point-in-time recovery | Enabled       |

### Global Secondary Index

| Configuration | Value             |
| ------------- | ----------------- |
| Index name    | `city-index`      |
| Partition key | `city_normalized` |
| Sort key      | `L_ListingID`     |
| Projection    | ALL               |

The `city_normalized` attribute is generated during the import process to support case-insensitive city searches.

Records without a valid city are excluded from the secondary index while remaining accessible through the base table.

### Database Access Patterns

| API Operation                      | DynamoDB Operation    |
| ---------------------------------- | --------------------- |
| Retrieve a specific property       | GetItem               |
| Retrieve properties by city        | Query                 |
| Retrieve general property listings | Bounded Scan          |
| Application health check           | No database operation |

The application preserves the existing seven-field JSON response structure and string-based attribute types.

Unlike the original CSV implementation, unfiltered DynamoDB scans do not guarantee listing order.

---

## 7. API Endpoints

| Method | Endpoint                      | Description                    |
| ------ | ----------------------------- | ------------------------------ |
| GET    | `/health`                     | Application health and version |
| GET    | `/properties`                 | Retrieve up to 50 properties   |
| GET    | `/properties?city=Sacramento` | Retrieve properties by city    |
| GET    | `/properties/<listing_id>`    | Retrieve a specific property   |

### Health Check Example

```bash
curl http://localhost:8080/health
```

Expected response:

```json
{
  "status": "ok",
  "version": "1.1"
}
```

### Property Search Examples

```bash
curl http://localhost:8080/properties

curl "http://localhost:8080/properties?city=Sacramento"

curl http://localhost:8080/properties/R100001
```

Requests for nonexistent listing identifiers return HTTP 404.

City searches are case-insensitive and return a maximum of 50 records.

---

## 8. Security Architecture

The infrastructure separates application permissions, infrastructure permissions, and network access controls.

### IAM Roles

| Role                           | Responsibility                                            |
| ------------------------------ | --------------------------------------------------------- |
| ECS Task Execution Role        | Retrieve container images and publish CloudWatch logs     |
| ECS Application Task Role      | Read property records from DynamoDB                       |
| GitHub Actions Deployment Role | Publish container images and deploy application revisions |

The application task role follows the principle of least privilege.

Permitted DynamoDB operations:

- `dynamodb:GetItem` on the Properties table.
- `dynamodb:Scan` on the Properties table.
- `dynamodb:Query` on the city-index.

Database modification and deletion permissions are not granted to the application role.

The existing GitHub Actions OIDC provider and deployment role will be reused and updated during CI/CD integration.

### Security Groups

| Security Group | Direction | Port | Source or Destination |
| -------------- | --------- | ---: | --------------------- |
| ALB            | Inbound   |   80 | Internet              |
| ALB            | Outbound  | 8080 | ECS security group    |
| ECS            | Inbound   | 8080 | ALB security group    |
| ECS            | Outbound  |  443 | IPv4 destinations     |

ECS tasks are designed to operate in private subnets without public IP addresses.

Security group references are used instead of fixed task IP addresses to support dynamic task replacement.

The training deployment currently uses HTTP. HTTPS termination and certificate management would be required for a public production deployment.

---

## 9. Containerization and Image Management

PropertyLite is packaged as a Docker container and stored in Amazon ECR.

### Container Configuration

| Component          | Configuration           |
| ------------------ | ----------------------- |
| Base image         | `python:3.12-slim`      |
| Architecture       | Linux AMD64             |
| Application server | Gunicorn                |
| Application port   | 8080                    |
| Worker processes   | 1                       |
| Threads            | 4                       |
| Runtime user       | Non-root                |
| Data storage       | External DynamoDB table |

An allowlist-based `.dockerignore` prevents unnecessary files, datasets, and credentials from entering the Docker build context.

The application image contains the application source code and runtime dependencies but does not contain the property dataset.

### ECR Configuration

| Configuration            | Value                       |
| ------------------------ | --------------------------- |
| Repository               | `property-api`              |
| Image tag mutability     | Immutable                   |
| Image versioning         | Git commit SHA              |
| Encryption               | AES256                      |
| Scan on push             | Enabled at repository level |
| Tagged image retention   | Latest 10                   |
| Untagged image retention | 1 day                       |

Image lifecycle policies reduce unnecessary storage accumulation. Images required for rollback must remain available in the registry.

### Vulnerability Scan Results

The initial image vulnerability scan completed successfully against the Linux AMD64 image manifest.

| Severity |   Findings |
| -------- | ---------: |
| Critical | 0 reported |
| High     |         15 |
| Medium   |         11 |
| Low      |          3 |
| Total    |         29 |

The findings require further review before the image can be considered security-validated.

---

## 10. Infrastructure Deployment

### Prerequisites

- Configured AWS CLI credentials.
- Terraform.
- Docker with WSL2 integration.
- Python and a virtual environment.
- Access to the authorized sanitized property dataset.

### Initialize Terraform

From the repository root:

```bash
cd week-12/terraform

cp terraform.tfvars.example terraform.tfvars

terraform init
terraform fmt
terraform validate
```

### Review and Provision Infrastructure

```bash
terraform plan -out=capstone.tfplan

terraform show -no-color capstone.tfplan

terraform apply capstone.tfplan
```

Always review the execution plan before applying infrastructure changes.

At the current implementation stage, Terraform provisions networking, DynamoDB, IAM roles, security groups, and the ECR repository.

The ALB and ECS service will be integrated in the next phase.

### Import the Sanitized Dataset

From the repository root:

```bash
source .venv/bin/activate

python -m pip install -r week-12/scripts/requirements.txt
```

Verify dataset integrity:

```bash
cd ~/propertylite-data/sanitized

sha256sum -c properties.jsonl.sha256

cd ~/IDX-Exchange-AWS-Cloud
```

Perform a dry run:

```bash
python week-12/scripts/import_dynamodb.py \
  --file ~/propertylite-data/sanitized/properties.jsonl
```

Execute the import:

```bash
python week-12/scripts/import_dynamodb.py \
  --file ~/propertylite-data/sanitized/properties.jsonl \
  --table Properties \
  --region us-east-1 \
  --execute
```

The import script validates the dataset schema and synthetic identifiers before writing records to DynamoDB.

Existing items with matching primary keys are overwritten during import.

### Run the Application Locally

```bash
python -m pip install -r propertylite/requirements.txt

export AWS_REGION=us-east-1
export DYNAMODB_TABLE=Properties
export DYNAMODB_CITY_INDEX=city-index

python propertylite/app.py
```

The application uses the locally configured AWS credential chain to access DynamoDB.

No static AWS credentials are embedded in the application.

### Build the Container Image

Ensure the application source files are committed before generating the image tag.

```bash
IMAGE_TAG=$(git rev-parse HEAD)

docker build \
  --platform linux/amd64 \
  -t "property-api:${IMAGE_TAG}" \
  propertylite/
```

### Authenticate and Push to ECR

```bash
ECR_URI=$(terraform \
  -chdir=week-12/terraform \
  output -raw ecr_repository_url)

ECR_REGISTRY="${ECR_URI%%/*}"

IMAGE_URI="${ECR_URI}:${IMAGE_TAG}"

aws ecr get-login-password \
  --region us-east-1 \
  | docker login \
      --username AWS \
      --password-stdin "$ECR_REGISTRY"

docker tag "property-api:${IMAGE_TAG}" "$IMAGE_URI"

docker push "$IMAGE_URI"
```

This manual image publication process is used for initial infrastructure bootstrapping. Subsequent application deployments will be automated through GitHub Actions.

---

## 11. Troubleshooting and Lessons Learned

### ECR Vulnerability Scanning and OCI Image Indexes

**Issue**

Attempting to retrieve or initiate a vulnerability scan using the image tag resulted in:

```text
ScanNotFoundException
UnsupportedImageTypeException
```

ECR identified the unsupported media type as:

```text
application/vnd.oci.image.index.v1+json
```

**Root Cause**

The image tag referenced an OCI image index rather than an individual executable container image manifest.

Docker BuildKit's default provenance attestations can produce an image index even when building for a single target platform.

**Resolution**

Inspect the published image:

```bash
docker buildx imagetools inspect "$IMAGE_URI"
```

Extract the Linux AMD64 manifest digest:

```bash
AMD64_DIGEST=$(docker buildx imagetools inspect \
  "$IMAGE_URI" --raw \
  | python3 -c '
import json, sys

index = json.load(sys.stdin)

for manifest in index["manifests"]:
    platform = manifest.get("platform", {})

    if (
        platform.get("os") == "linux"
        and platform.get("architecture") == "amd64"
    ):
        print(manifest["digest"])
        break
')
```

Retrieve vulnerability findings using the platform-specific digest:

```bash
aws ecr describe-image-scan-findings \
  --repository-name property-api \
  --image-id imageDigest="$AMD64_DIGEST" \
  --region us-east-1
```

If no scan exists, initiate a basic scan using `aws ecr start-image-scan` with the same digest.

**Result**

The platform-specific scan returned `COMPLETE`.

This approach preserves the original immutable image tag and build provenance metadata without requiring the image to be rebuilt.

### Vulnerability Assessment and Residual Risk

Amazon ECR identified 29 operating system vulnerability findings, including 15 high-severity findings distributed across the following packages:

- OpenSSL: 9
- util-linux: 4
- glibc: 2

No critical-severity findings were reported.

The findings are documented as known security limitations of the current container image. Comprehensive CVE remediation and dependency auditing are deferred beyond the current capstone scope.

The image is intended for a controlled training environment rather than unrestricted production use. Before a real production release, affected packages should be reviewed, updated where applicable, and rescanned.

Recommended future improvements include automated dependency auditing, periodic base image updates, and vulnerability-based CI/CD deployment gates.

### Additional Engineering Decisions

- Use allowlist-based sanitization instead of relying solely on removal of known sensitive columns.
- Preserve the Week 4 synthetic listing identifier convention.
- Use a DynamoDB GSI rather than scanning the entire table for city searches.
- Preserve the existing API response types during database migration.
- Separate ECS execution permissions from application permissions.
- Reference security groups instead of dynamic task IP addresses.
- Use immutable Git SHA image tags to support deployment traceability and rollback.
- Run the application container as a non-root user.

---

## 12. Cost Management

The infrastructure is designed to balance operational maturity with the cost constraints of a training environment.

Cost management measures include:

- A single NAT Gateway.
- Right-sized ECS Fargate tasks.
- DynamoDB on-demand capacity.
- A DynamoDB Gateway Endpoint.
- ECR image lifecycle policies.
- Configurable ECS desired task count.
- Infrastructure teardown between extended development sessions.

Primary billable components include NAT Gateway usage, public IPv4 addresses, DynamoDB requests and storage, backups, ECR storage, and future ALB and Fargate resources.

The infrastructure is not intended to remain running indefinitely after capstone validation.

---

## 13. Infrastructure Teardown

From the Terraform directory:

```bash
cd week-12/terraform

terraform plan -destroy
```

Review the resources scheduled for deletion before proceeding:

```bash
terraform destroy
```

Teardown removes resources managed by the Week 12 Terraform configuration, including the DynamoDB table and ECR repository.

Stored property records and container images will be deleted.

Before teardown, retain:

- The validated sanitized JSONL dataset.
- The dataset checksum.
- Application source code.
- Terraform configuration.
- Deployment and validation evidence.

The existing GitHub OIDC provider and deployment role are currently external to the Week 12 Terraform state and are not removed by this teardown.

---

## 14. Validation and Evidence

Implementation evidence is maintained in the `week-12/evidence/` directory.

Evidence covers the following areas:

| Area                   | Validation                                               |
| ---------------------- | -------------------------------------------------------- |
| Networking             | VPC, subnets, NAT Gateway, routes, VPC endpoint          |
| Database               | Table configuration, GSI, record counts, query results   |
| IAM                    | Allowed and denied permission simulations                |
| Network Security       | ALB and ECS security group rules                         |
| Container              | Non-root execution, image contents, health endpoint      |
| ECR                    | Image metadata, lifecycle policy, vulnerability findings |
| Infrastructure as Code | Terraform validation and convergence                     |

Screenshots and CLI reports must not expose credentials, sensitive property records, or unnecessary account identifiers.

---

## 15. Remaining Implementation

The remaining capstone phases include:

- Provision the Application Load Balancer and target groups.
- Deploy ECS Fargate tasks into private subnets.
- Validate end-to-end API connectivity.
- Adapt the GitHub Actions OIDC deployment pipeline.
- Configure CloudWatch dashboards, alarms, and SNS notifications.
- Implement and demonstrate blue/green deployment.
- Simulate infrastructure failure and document recovery behavior.
- Complete infrastructure teardown and redeployment validation.
- Record the final architecture walkthrough.
- Complete SAA-C03 practice examinations and document weak domains.

The final deployment will be considered complete when the infrastructure is reproducible through Terraform, application deployments are automated, monitoring is operational, and the selected operational maturity exercises have been demonstrated and documented.

---

## References

- [AWS ECS Documentation](https://docs.aws.amazon.com/ecs/)
- [AWS DynamoDB Documentation](https://docs.aws.amazon.com/dynamodb/)
- [AWS ECR Documentation](https://docs.aws.amazon.com/ecr/)
- [AWS VPC Documentation](https://docs.aws.amazon.com/vpc/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Docker Build Documentation](https://docs.docker.com/build/)
- [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html)
