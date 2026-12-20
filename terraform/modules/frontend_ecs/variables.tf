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

variable "public_subnet_ids" {
  description = "Public subnet IDs where frontend ECS tasks are placed"
  type        = list(string)
}

variable "alb_arn" {
  description = "ARN of the public Application Load Balancer"
  type        = string
}

variable "alb_port" {
  description = "Primary HTTP listener port on the public ALB (8081 for dev, 80 for prod)"
  type        = number
  default     = 8081
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN for HTTPS (port 443) listener"
  type        = string
  default     = ""
}

variable "enable_https" {
  description = "Whether to create the HTTPS (port 443) listener on the public ALB"
  type        = bool
  default     = false
}

variable "ecs_tasks_sg_id" {
  description = "Security group ID for public frontend ECS tasks"
  type        = string
}

variable "ecs_cluster_id" {
  description = "Shared ECS Cluster ID"
  type        = string
}

variable "ecs_task_execution_role_arn" {
  description = "IAM role ARN for ECS task execution"
  type        = string
}

variable "ecs_task_role_arn" {
  description = "IAM role ARN for ECS tasks"
  type        = string
}

variable "frontend_image" {
  description = "Container image URI for the Go + HTMX + React frontend"
  type        = string
  default     = "public.ecr.aws/nginx/nginx:alpine"
}

variable "container_port" {
  description = "Port exposed by the frontend container"
  type        = number
  default     = 8080
}

variable "api_gateway_url" {
  description = "API Gateway URL used by the frontend to reach catalog and orders microservices"
  type        = string
}

variable "desired_count" {
  description = "Desired number of frontend ECS tasks"
  type        = number
  default     = 1
}

variable "task_cpu" {
  description = "CPU units for the frontend ECS task definition"
  type        = string
  default     = "256"
}

variable "task_memory" {
  description = "Memory (MiB) for the frontend ECS task definition"
  type        = string
  default     = "512"
}
