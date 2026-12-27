# AWS ECS Fargate Microservices & DevSecOps Platform

A production-ready microservices platform built with **Go**, **HTMX + React 18**, **Docker (Distroless)**, **OpenTofu & Terragrunt**, and **GitHub Actions (OIDC)** on **Amazon ECS Fargate**.

---

## Architecture Overview

![AWS Architecture Diagram](docs/aws-architecture.png)

```mermaid
flowchart TB
    Client["Client Browser"] -->|"https://prakriti.website"| R53["Route 53 + ACM (*.prakriti.website)"]
    R53 --> PubALB["Public ALB (:80 / :443)"]
    PubALB --> Frontend["frontend-svc (Go + HTMX + React :8080)\nPublic Subnets · Shared ECS Cluster"]

    Frontend -->|"https://api.prakriti.website"| APIGW["API Gateway v2 (HTTP API)"]
    APIGW --> VPCLink["VPC Link (Private Subnets)"]
    VPCLink --> IntALB["Internal ALB (:80 / :8080 Test)"]

    IntALB -->|"/api/catalog/*"| Catalog["catalog-svc (Go :8081)\nPrivate Subnets · NAT Gateway"]
    IntALB -->|"/api/orders/*"| Orders["orders-svc (Go :8082)\nPrivate Subnets · NAT Gateway"]

    Catalog --> RDS["RDS PostgreSQL 16\n(Private Subnets · Secrets Manager)"]
    Orders --> RDS

    Catalog -.->|"Outbound AWS & Internet"| NAT["NAT Gateway\n(Public Subnet 1 + EIP)"]
    Orders -.-> NAT
    Catalog -.->|"Free S3 / ECR Layers"| S3GW["S3 Gateway\nVPC Endpoint"]
    Orders -.-> S3GW
```

### Key Features
- **3 Go Services (Distroless Non-Root Containers)**:
  - **`services/frontend` (`:8080`)**: Go `html/template` + **HTMX** server-rendered partials + **React 18** interactive Order Builder, deployed in **public subnets** behind the Public ALB.
  - **`services/catalog` (`:8081`)**: Go REST microservice with PostgreSQL persistence (`catalog_items` table + in-memory fallback for local dev/tests).
  - **`services/orders` (`:8082`)**: Go REST microservice with PostgreSQL persistence (`orders` table + JSONB line items + in-memory fallback).
- **Private Backend Tier (NAT Gateway + S3 Gateway Endpoint)**: Backend ECS tasks and RDS PostgreSQL run in private subnets with outbound AWS/API access routed through a **NAT Gateway** (Elastic IP in Public Subnet 1), while keeping the **S3 Gateway VPC Endpoint** integrated for direct S3/ECR layer pulls.
- **Single Shared ECS Cluster, Mixed Deployment Strategies**:
  - **Dev**: ECS Rolling Updates with circuit breaker rollback.
  - **Prod**: Rolling Update for `frontend-svc`; **AWS CodeDeploy Canary (`CodeDeployDefault.ECSCanary10Percent5Minutes`)** via the Internal ALB (`:80` live / `:8080` test) for `catalog-svc` and `orders-svc`.
- **Path-Based Routing via API Gateway + Internal ALB**: `api.prakriti.website` routes `/api/catalog*` and `/api/orders*` through an API Gateway v2 **VPC Link** to one Internal ALB.
- **Matrix CI/CD (`.github/workflows/main.yml`)**: Security gates (Gitleaks, Trivy, Checkov, Gosec, CodeQL, Go tests) followed by a 3-service matrix that builds, pushes to `enterprise-frontend`, `enterprise-catalog`, and `enterprise-orders` ECRs, and deploys directly to `prod`.

---

## Repository Layout

```text
.
├── .github/workflows/
│   ├── main.yml                            # Security/test gates + 3-service matrix build & prod deploy
│   ├── ci.yml                              # PR validation checks
│   └── terraform-drift.yml                 # Scheduled/manual Terraform drift detection
├── services/
│   ├── frontend/                           # Go + HTMX + React 18 UI & API Gateway proxy (:8080)
│   ├── catalog/                            # Go Catalog microservice + PostgreSQL (:8081)
│   └── orders/                             # Go Orders microservice + PostgreSQL (:8082)
├── gateway/
│   └── nginx.conf                          # Local path-based Nginx reverse proxy
├── docker-compose.yml                      # Local multi-container stack (gateway + 3 services)
├── terraform/
│   ├── main.tf                             # Root module wiring
│   ├── variables.tf / outputs.tf
│   ├── dev.tfvars / prod.tfvars            # Per-environment & per-service ECS sizing
│   ├── tests/environments.tftest.hcl       # Offline mocked Terraform native tests
│   └── modules/
│       ├── security/                       # IAM roles, ECR lookup, SSM Parameter Store
│       ├── networking/                     # Public & private subnets, NAT Gateway, ALBs, SGs, S3 Gateway Endpoint
│       ├── dns/                            # Route 53 Alias records + wildcard ACM (*.prakriti.website)
│       ├── database/                       # RDS PostgreSQL 16 (private subnets, Secrets Manager)
│       ├── backend_microservices/          # Shared ECS cluster, Internal ALB rules, CodeDeploy Canary
│       ├── apigateway/                     # API Gateway v2 HTTP API, VPC Link, custom domain mapping
│       └── frontend_ecs/                   # Public subnet frontend ECS service & Public ALB target group
└── terragrunt/
    ├── root.hcl                            # Shared S3 remote state & common inputs
    ├── dev/terragrunt.hcl                  # Dev environment config
    └── prod/terragrunt.hcl                 # Prod environment config
```

---

## Local Development

Run all three Go services locally (uses in-memory stores automatically when `DB_HOST` is unset):

```powershell
# Terminal 1
cd services/catalog; go run .

# Terminal 2
cd services/orders; go run .

# Terminal 3
cd services/frontend; go run .
# Open http://localhost:8080
```

Or run with Docker Compose (Nginx gateway on `:8080`):

```powershell
docker compose up --build
```

Run Go unit tests:

```powershell
cd services/catalog; go test -v ./...
cd services/orders; go test -v ./...
cd services/frontend; go test -v ./...
```

---

## Infrastructure Deployment (Terragrunt / OpenTofu)

### Prerequisites
- **OpenTofu `>= 1.10.0`**: Required for native S3 state locking (`use_lockfile = true`). If Terraform is also installed, set `TG_TF_PATH=tofu` (or `TERRAGRUNT_TFPATH=tofu`) when running Terragrunt.
- **AWS OIDC Role**: `github-actions-ecs-deploy-role` trusting `prakrit55/microservices-infra` (`ref:refs/heads/main`, `dev`, `prod`, `production`).
- **GitHub Repository Secret**: `AWS_ROLE_TO_ASSUME` = `arn:aws:iam::271643857832:role/github-actions-ecs-deploy-role`.
- **ECR Repositories**: `enterprise-frontend`, `enterprise-catalog`, `enterprise-orders` in `us-east-1`.
- **VPC DNS Attributes**: Ensure `enableDnsSupport` and `enableDnsHostnames` are `true` on the VPC for Interface VPC Endpoints.

### Terragrunt Commands

```powershell
# Prod
cd terragrunt/prod
terragrunt init
terragrunt plan
terragrunt apply

# Dev
cd terragrunt/dev
terragrunt init
terragrunt plan
terragrunt apply
```

### Offline OpenTofu Validation & Tests

```powershell
cd terraform
tofu fmt -recursive -check
tofu validate
tofu test
```

### Local Checkov Security Scan (IaC, Dockerfiles & GitHub Actions)

```powershell
# Scan all configured frameworks using .checkov.yaml
checkov -d . --config-file .checkov.yaml

# Scan OpenTofu / Terraform configs only
checkov -d terraform --framework terraform --config-file .checkov.yaml

# Scan Dockerfiles only
checkov -d . --framework dockerfile --config-file .checkov.yaml
```
