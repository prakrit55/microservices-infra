variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the API Gateway v2 VPC Link"
  type        = list(string)
}

variable "vpc_link_sg_id" {
  description = "Security group ID for the API Gateway v2 VPC Link ENIs"
  type        = string
}

variable "internal_alb_listener_arn" {
  description = "ARN of the Internal Application Load Balancer HTTP listener"
  type        = string
}

variable "api_domain_name" {
  description = "Optional API Gateway custom domain name (e.g., api.prakriti.website)"
  type        = string
  default     = ""
}

variable "enable_api_mapping" {
  description = "Whether to map the API Gateway stage to the custom domain name"
  type        = bool
  default     = false
}
