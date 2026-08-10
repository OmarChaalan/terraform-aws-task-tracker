# AWS Task Tracker on ECS Fargate with Terraform

![Terraform](https://img.shields.io/badge/Terraform-IaC-844FBA?logo=terraform)
![AWS](https://img.shields.io/badge/AWS-Cloud-232F3E?logo=amazonaws)
![ECS](https://img.shields.io/badge/Amazon_ECS-Fargate-FF9900?logo=amazonecs)
![Docker](https://img.shields.io/badge/Docker-Containerized-2496ED?logo=docker)
![Python](https://img.shields.io/badge/Python-Flask-3776AB?logo=python)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-CI%2FCD-2088FF?logo=githubactions)

A production-style AWS project that deploys a containerized Flask task-tracking application to Amazon ECS Fargate using Terraform.

The architecture uses two Availability Zones, private application and database subnets, an Application Load Balancer, CloudFront, a private S3 origin, Amazon RDS for MySQL, secure configuration injection, centralized logging, monitoring, and GitHub Actions with AWS OIDC authentication.

## Architecture

```mermaid
flowchart TB
    User["Users"] --> CF["Amazon CloudFront"]

    CF -->|"Dynamic requests"| ALB["Application Load Balancer"]
    CF -->|"/static/*"| S3["Private S3 bucket"]

    ALB --> TG["IP-based ECS target group"]

    subgraph VPC["VPC across two Availability Zones"]
        subgraph Public["Public subnets"]
            ALB
            NAT1["NAT Gateway"]
            NAT2["NAT Gateway"]
        end

        subgraph AppTier["Private application subnets"]
            ECS1["ECS Fargate task"]
            ECS2["ECS Fargate task"]
        end

        subgraph DatabaseTier["Private database subnets"]
            RDS["Amazon RDS MySQL Multi-AZ"]
        end
    end

    TG --> ECS1
    TG --> ECS2

    ECS1 --> RDS
    ECS2 --> RDS

    ECS1 --> SSM["SSM Parameter Store"]
    ECS2 --> SSM
    ECS1 --> Secrets["AWS Secrets Manager"]
    ECS2 --> Secrets

    ECR["Amazon ECR"] --> ECS1
    ECR --> ECS2

    ECS1 --> Logs["CloudWatch Logs"]
    ECS2 --> Logs

    GHA["GitHub Actions"] -->|"OIDC federation"| AWS["AWS"]
```

## Architecture evolution

This repository documents an infrastructure migration rather than two duplicated projects.

| Version | Compute architecture | Source |
|---|---|---|
| Version 1 | EC2 launch template, Auto Scaling Group, instance target group and bootstrap script | [`v1.0.0-ec2-asg`](https://github.com/OmarChaalan/terraform-aws-task-tracker/tree/v1.0.0-ec2-asg) |
| Version 2 | Docker, Amazon ECR, ECS Fargate and IP-based target group | [`v2.0.0-ecs-fargate`](https://github.com/OmarChaalan/terraform-aws-task-tracker/tree/v2.0.0-ecs-fargate) |

The migration was performed without immediately cutting over normal traffic:

1. The container image was tested locally and pushed to ECR.
2. The Fargate service was deployed with one task.
3. A temporary ALB listener rule routed requests containing `X-ECS-Test: true` to ECS.
4. The ECS health endpoint and database-backed application page were tested.
5. The service was scaled to two healthy tasks.
6. The ALB default action was changed from the EC2 target group to the ECS target group.
7. The EC2 Auto Scaling Group was scaled to zero for rollback.
8. After verification, the EC2-only infrastructure was removed.

## AWS services

- **Amazon VPC** — public, private application and private database subnets across two Availability Zones.
- **Amazon ECS Fargate** — runs two containerized Flask tasks without managing EC2 instances.
- **Amazon ECR** — stores the private application image and scans images when pushed.
- **Application Load Balancer** — forwards application traffic to an IP-based ECS target group.
- **Amazon CloudFront** — provides the public HTTPS endpoint and routes static requests to S3.
- **Amazon S3** — privately stores static CSS served through CloudFront Origin Access Control.
- **Amazon RDS for MySQL** — encrypted Multi-AZ database in private subnets.
- **AWS Systems Manager Parameter Store** — stores the database endpoint, port, name and username.
- **AWS Secrets Manager** — supplies the RDS-managed database password to ECS.
- **Amazon CloudWatch** — stores container logs, application metrics, alarms and the operational dashboard.
- **AWS IAM and GitHub OIDC** — allow GitHub Actions to access AWS without long-lived access keys.

## Container design

The application image uses:

- A multi-stage Docker build.
- Python 3.12.
- Gunicorn as the application server.
- A non-root application user.
- A container health check against `/health`.
- Environment-based database configuration.
- SQLite support for local development.
- MySQL connectivity for ECS through `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` and `DB_PASSWORD`.

The ECS task definition uses:

- Fargate launch type.
- `awsvpc` networking.
- Private application subnets.
- No public IP address.
- CloudWatch Logs.
- SSM Parameter Store and Secrets Manager injection.
- Separate execution and task IAM roles.

## Security controls

- ECS tasks and RDS run in private subnets.
- RDS is not publicly accessible.
- Security-group references restrict traffic between the ALB, application and database tiers.
- Database credentials are not stored in the Docker image or Terraform source.
- The RDS master password is managed through Secrets Manager.
- S3 public access is blocked.
- CloudFront accesses static assets using Origin Access Control.
- S3 and RDS encryption at rest are enabled.
- GitHub Actions authenticates through short-lived OIDC credentials.
- IAM permissions required for ECS role management are restricted to the project’s ECS roles.
- Terraform state is stored remotely in an encrypted, versioned S3 bucket.

## Monitoring

The deployment includes:

- ECS container logs in `/ecs/dev-task-tracker`.
- An ALB 5xx alarm.
- An ECS service CPU alarm.
- An RDS low-storage alarm.
- A CloudWatch dashboard showing:
  - ALB 5xx responses.
  - ECS service CPU utilization.
  - RDS free storage.

## Repository structure

```text
.
├── .github/
│   └── workflows/
│       └── terraform.yml
├── app/
│   ├── .dockerignore
│   ├── Dockerfile
│   ├── app.py
│   ├── requirements.txt
│   ├── static/
│   │   └── styles.css
│   └── templates/
│       └── index.html
├── bootstrap/
│   ├── github-actions-policy.tf
│   ├── github-oidc.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── providers.tf
│   ├── variables.tf
│   └── versions.tf
├── environments/
│   └── dev/
│       ├── backend.tf
│       ├── ecs.tf
│       ├── main.tf
│       ├── outputs.tf
│       ├── providers.tf
│       ├── variables.tf
│       └── versions.tf
└── modules/
    └── vpc/
        ├── main.tf
        ├── outputs.tf
        └── variables.tf
```

## Prerequisites

- Terraform
- AWS CLI configured with permission to provision the infrastructure
- Docker
- Git
- An AWS account
- A GitHub repository for the OIDC trust configuration

Local `.tfvars`, Terraform state, plan files, databases and environment files are excluded through `.gitignore`.

## Deployment overview

### 1. Bootstrap remote state and GitHub OIDC

```bash
cd bootstrap
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

The bootstrap configuration creates:

- The Terraform state S3 bucket.
- State-locking infrastructure.
- The GitHub OIDC provider.
- The GitHub Actions IAM role and policies.

### 2. Initialize the development environment

```bash
cd ../environments/dev
terraform init
terraform fmt -check
terraform validate
```

Provide environment-specific variable values through an untracked `.tfvars` file when required.

### 3. Create ECR for the initial image

For the first deployment only, create the repository before pushing the image:

```bash
terraform apply -target=aws_ecr_repository.app
```

Targeted applies should be reserved for this initial image-repository bootstrap.

### 4. Build and push the container

From the repository root:

```bash
docker build -t task-tracker:v2 ./app
```

Authenticate Docker to ECR:

```bash
aws ecr get-login-password --region us-east-1 \
  | docker login \
      --username AWS \
      --password-stdin <aws-account-id>.dkr.ecr.us-east-1.amazonaws.com
```

Tag and push:

```bash
docker tag task-tracker:v2 \
  <aws-account-id>.dkr.ecr.us-east-1.amazonaws.com/dev-task-tracker:v2

docker push \
  <aws-account-id>.dkr.ecr.us-east-1.amazonaws.com/dev-task-tracker:v2
```

### 5. Deploy the complete stack

```bash
cd environments/dev
terraform plan
terraform apply
```

## Validation

Check the public application:

```bash
curl -I "$(terraform output -raw cloudfront_url)"
```

Check ECS deployment status:

```bash
aws ecs describe-services \
  --cluster "$(terraform output -raw ecs_cluster_name)" \
  --services "$(terraform output -raw ecs_service_name)" \
  --region us-east-1
```

Check ECS target health:

```bash
TG_ARN=$(aws elbv2 describe-target-groups \
  --names dev-task-tracker-ecs-tg \
  --region us-east-1 \
  --query "TargetGroups[0].TargetGroupArn" \
  --output text)

aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" \
  --region us-east-1
```

## CI/CD

The GitHub Actions workflow:

1. Checks out the repository.
2. Authenticates to AWS through OIDC.
3. Installs Terraform.
4. Initializes the development environment.
5. checks formatting.
6. Validates the Terraform configuration.
7. Produces a Terraform plan.
8. Applies approved changes from `main`.

No long-lived AWS access keys are stored in GitHub.

The current workflow automates Terraform delivery. Building and publishing a new application image remains an explicit Docker/ECR step.

## Cost notice

This architecture provisions billable AWS services, including:

- Two NAT gateways.
- ECS Fargate tasks.
- A Multi-AZ RDS database.
- An Application Load Balancer.
- CloudFront and S3 usage.
- CloudWatch logs and metrics.

Review AWS pricing and destroy unused development infrastructure when appropriate.

## Current limitations and future improvements

- Replace startup-time table creation with Alembic database migrations.
- Add ECS service auto scaling.
- Use immutable ECR image tags or image digests.
- Automate image build, security scanning and ECS deployment in CI/CD.
- Add a custom domain and ACM certificates.
- Encrypt the CloudFront-to-ALB origin connection with HTTPS.
- Restrict direct ALB access to CloudFront.
- Add AWS WAF.
- Add VPC endpoints to reduce NAT dependency.
- Migrate Terraform state locking from the deprecated DynamoDB setting to the S3 lockfile mechanism.
- Add automated application and infrastructure tests.