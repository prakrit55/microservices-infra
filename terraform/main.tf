terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    bucket       = "enterprise-terraform-state-271643857832"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

# -----------------------------------------------------------------------------
# Security Module (Single Shared ECR, Per-Env IAM, GitHub OIDC & SSM Params)
# -----------------------------------------------------------------------------
module "security" {
  source = "./modules/security"

  project_name         = var.project_name
  environment          = var.environment
  github_repository    = var.github_repository
  ssm_parameter_prefix = var.ssm_parameter_prefix
  ecr_repository_name  = var.ecr_repository_name
  # create_oidc_provider = var.create_oidc_provider
}

# -----------------------------------------------------------------------------
# Networking Module (Subnets, Route Table, Security Groups & ALB in Existing VPC)
# -----------------------------------------------------------------------------
module "networking" {
  source = "./modules/networking"

  project_name         = "${var.project_name}-${var.environment}"
  aws_region           = var.aws_region
  vpc_id               = var.vpc_id
  internet_gateway_id  = var.internet_gateway_id
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  container_port       = var.container_port
  catalog_port         = var.catalog_port
  orders_port          = var.orders_port
}

# -----------------------------------------------------------------------------
# Route 53 DNS & ACM Certificate (dev.prakriti.website / prod.prakriti.website)
# -----------------------------------------------------------------------------
module "dns" {
  source = "./modules/dns"

  domain_name     = var.domain_name
  route53_zone_id = var.route53_zone_id
  subdomain       = var.subdomain
  alb_dns_name    = module.networking.alb_dns_name
  alb_zone_id     = module.networking.alb_zone_id
}

# -----------------------------------------------------------------------------
# RDS PostgreSQL Database (Private Subnets, Encrypted, Secrets Manager)
# -----------------------------------------------------------------------------
module "database" {
  source = "./modules/database"

  project_name       = var.project_name
  environment        = var.environment
  private_subnet_ids = module.networking.private_subnet_ids
  rds_sg_id          = module.networking.rds_sg_id
}

# -----------------------------------------------------------------------------
# Private Backend Microservices (Private Subnets, Internal ALB, API Gateway)
# -----------------------------------------------------------------------------
module "backend_microservices" {
  source = "./modules/backend_microservices"

  project_name                  = var.project_name
  environment                   = var.environment
  aws_region                    = var.aws_region
  vpc_id                        = module.networking.vpc_id
  private_subnet_ids            = module.networking.private_subnet_ids
  internal_alb_arn              = module.networking.internal_alb_arn
  backend_ecs_tasks_sg_id       = module.networking.backend_ecs_tasks_sg_id
  ecs_task_execution_role_arn   = module.security.ecs_task_execution_role_arn
  ecs_task_execution_role_name  = module.security.ecs_task_execution_role_name
  ecs_task_role_arn             = module.security.ecs_task_role_arn
  codedeploy_role_arn           = module.security.codedeploy_role_arn
  deployment_config_name        = var.deployment_config_name
  alb_test_port                 = var.alb_test_port
  blue_termination_action       = var.blue_termination_action
  blue_termination_wait_minutes = var.blue_termination_wait_minutes
  db_host                       = module.database.db_address
  db_port                       = module.database.db_port
  db_name                       = module.database.db_name
  db_master_user_secret_arn     = module.database.db_master_user_secret_arn
  api_key_parameter_arn         = module.security.api_key_parameter_arn
  catalog_image                 = var.catalog_image
  orders_image                  = var.orders_image
  catalog_port                  = var.catalog_port
  orders_port                   = var.orders_port
  desired_count                 = var.desired_count
  task_cpu                      = var.task_cpu
  task_memory                   = var.task_memory
  catalog_cpu                   = var.catalog_cpu
  catalog_memory                = var.catalog_memory
  catalog_desired_count         = var.catalog_desired_count
  orders_cpu                    = var.orders_cpu
  orders_memory                 = var.orders_memory
  orders_desired_count          = var.orders_desired_count
}

# -----------------------------------------------------------------------------
# API Gateway v2 + VPC Link (Routes Traffic to Private Internal ALB)
# -----------------------------------------------------------------------------
module "apigateway" {
  source = "./modules/apigateway"

  project_name              = var.project_name
  environment               = var.environment
  private_subnet_ids        = module.networking.private_subnet_ids
  vpc_link_sg_id            = module.networking.vpc_link_sg_id
  internal_alb_listener_arn = module.backend_microservices.internal_alb_listener_arn
  api_domain_name           = module.dns.api_fqdn
}

# -----------------------------------------------------------------------------
# Frontend ECS Service (Public Subnets, Same Cluster, Public ALB)
# -----------------------------------------------------------------------------
module "frontend_ecs" {
  source = "./modules/frontend_ecs"

  project_name                  = var.project_name
  environment                   = var.environment
  aws_region                    = var.aws_region
  vpc_id                        = module.networking.vpc_id
  public_subnet_ids             = module.networking.public_subnet_ids
  alb_arn                       = module.networking.alb_arn
  alb_port                      = var.alb_port
  acm_certificate_arn           = module.dns.acm_certificate_arn
  ecs_tasks_sg_id               = module.networking.ecs_tasks_sg_id
  ecs_cluster_id                = module.backend_microservices.ecs_cluster_id
  ecs_task_execution_role_arn   = module.security.ecs_task_execution_role_arn
  ecs_task_role_arn             = module.security.ecs_task_role_arn
  frontend_image                = var.frontend_image
  container_port                = var.container_port
  api_gateway_url               = "https://${module.dns.api_fqdn}"
  desired_count                 = coalesce(var.frontend_desired_count, var.desired_count)
  task_cpu                      = var.frontend_cpu != "" ? var.frontend_cpu : var.task_cpu
  task_memory                   = var.frontend_memory != "" ? var.frontend_memory : var.task_memory
  codedeploy_app_name           = module.backend_microservices.codedeploy_app_name
  codedeploy_role_arn           = module.security.codedeploy_role_arn
  deployment_config_name        = var.deployment_config_name
  alb_test_port                 = var.alb_test_port
  blue_termination_action       = var.blue_termination_action
  blue_termination_wait_minutes = var.blue_termination_wait_minutes
}
