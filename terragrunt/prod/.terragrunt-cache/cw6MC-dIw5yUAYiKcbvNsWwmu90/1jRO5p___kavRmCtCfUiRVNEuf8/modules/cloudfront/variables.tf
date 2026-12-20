variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "alb_dns_name" {
  description = "DNS name of the public Frontend Application Load Balancer"
  type        = string
}

variable "alb_port" {
  description = "HTTP port of the public Frontend ALB (8081 for dev, 80 for prod)"
  type        = number
  default     = 80
}

variable "enable_dns" {
  description = "Whether custom domain, ACM cert, and Route 53 Alias are enabled"
  type        = bool
  default     = false
}

variable "fqdn" {
  description = "Frontend custom domain FQDN (e.g., prakriti.website or dev.prakriti.website)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN (us-east-1) for CloudFront custom domain"
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Route 53 Hosted Zone ID for frontend Alias record"
  type        = string
  default     = ""
}
