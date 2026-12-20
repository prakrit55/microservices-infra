variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for backend ECS tasks, Internal ALB, and VPC Link"
  type        = list(string)
}

variable "internal_alb_arn" {
  description = "ARN of the Internal Application Load Balancer"
  type        = string
}

variable "backend_ecs_tasks_sg_id" {
  description = "Security group ID for private backend ECS tasks"
  type        = string
}

variable "codedeploy_role_arn" {
  description = "IAM role ARN for CodeDeploy ECS Blue/Green Canary deployments"
  type        = string
}

variable "deployment_config_name" {
  description = "CodeDeploy deployment strategy for prod/main (e.g., CodeDeployDefault.ECSCanary10Percent5Minutes)"
  type        = string
  default     = "CodeDeployDefault.ECSCanary10Percent5Minutes"
}

variable "alb_test_port" {
  description = "Test listener port on the Internal ALB for CodeDeploy Blue/Green Canary"
  type        = number
  default     = 8080
}

variable "blue_termination_action" {
  description = "CodeDeploy action for original Blue task set after cutover (TERMINATE or KEEP_ALIVE)"
  type        = string
  default     = "TERMINATE"
}

variable "blue_termination_wait_minutes" {
  description = "Minutes to wait before terminating original Blue task set"
  type        = number
  default     = 1440
}

variable "db_host" {
  description = "PostgreSQL database hostname"
  type        = string
  default     = ""
}

variable "db_port" {
  description = "PostgreSQL database port"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "PostgreSQL database name"
  type        = string
  default     = "microservices"
}

variable "db_master_user_secret_arn" {
  description = "Secrets Manager ARN for RDS-managed master credentials"
  type        = string
  default     = ""
}

variable "ecs_task_execution_role_name" {
  description = "IAM role name for ECS task execution (to attach Secrets Manager read policy)"
  type        = string
  default     = ""
}

variable "api_key_parameter_arn" {
  description = "SSM Parameter Store ARN for API_KEY (synced from Infisical)"
  type        = string
  default     = ""
}

variable "ecs_task_execution_role_arn" {
  description = "IAM role ARN for ECS task execution (ECR pull + CloudWatch Logs)"
  type        = string
}

variable "ecs_task_role_arn" {
  description = "IAM role ARN for ECS tasks"
  type        = string
}

variable "catalog_image" {
  description = "Container image URI for the catalog microservice"
  type        = string
  default     = "public.ecr.aws/nginx/nginx:alpine"
}

variable "orders_image" {
  description = "Container image URI for the orders microservice"
  type        = string
  default     = "public.ecr.aws/nginx/nginx:alpine"
}

variable "catalog_port" {
  description = "Container port for the catalog microservice"
  type        = number
  default     = 8081
}

variable "orders_port" {
  description = "Container port for the orders microservice"
  type        = number
  default     = 8082
}

variable "desired_count" {
  description = "Desired task count for each backend microservice"
  type        = number
  default     = 1
}

variable "task_cpu" {
  description = "CPU units for backend ECS task definitions"
  type        = string
  default     = "256"
}

variable "task_memory" {
  description = "Memory (MiB) for backend ECS task definitions"
  type        = string
  default     = "512"
}

variable "catalog_cpu" {
  description = "CPU units for the catalog ECS task (defaults to task_cpu if empty)"
  type        = string
  default     = ""
}

variable "catalog_memory" {
  description = "Memory (MiB) for the catalog ECS task (defaults to task_memory if empty)"
  type        = string
  default     = ""
}

variable "catalog_desired_count" {
  description = "Desired task count for the catalog ECS service (defaults to desired_count if null)"
  type        = number
  default     = null
}

variable "orders_cpu" {
  description = "CPU units for the orders ECS task (defaults to task_cpu if empty)"
  type        = string
  default     = ""
}

variable "orders_memory" {
  description = "Memory (MiB) for the orders ECS task (defaults to task_memory if empty)"
  type        = string
  default     = ""
}

variable "orders_desired_count" {
  description = "Desired task count for the orders ECS service (defaults to desired_count if null)"
  type        = number
  default     = null
}
