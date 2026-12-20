variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "vpc_id" {
  description = "Existing VPC ID created externally"
  type        = string
}

variable "internet_gateway_id" {
  description = "Existing Internet Gateway ID attached to the VPC (auto-discovered from vpc_id if empty)"
  type        = string
  default     = ""
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the two public subnets (auto-derived from VPC CIDR if empty)"
  type        = list(string)
  default     = []
}

variable "container_port" {
  description = "Port exposed by the application container"
  type        = number
}

variable "aws_region" {
  description = "AWS region for VPC Interface and Gateway Endpoints"
  type        = string
  default     = "us-east-1"
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for the two private subnets (auto-derived from VPC CIDR if empty)"
  type        = list(string)
  default     = []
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
