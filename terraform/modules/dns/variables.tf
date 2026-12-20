variable "domain_name" {
  description = "Root Route 53 hosted zone domain name (e.g., prakriti.website)"
  type        = string
}

variable "route53_zone_id" {
  description = "Existing Route 53 Hosted Zone ID (auto-discovered from domain_name if empty)"
  type        = string
  default     = ""
}

variable "subdomain" {
  description = "Subdomain prefix for the environment (e.g., dev or prod)"
  type        = string
  default     = ""
}

variable "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  type        = string
}

variable "alb_zone_id" {
  description = "Canonical hosted zone ID of the Application Load Balancer"
  type        = string
}

variable "api_subdomain" {
  description = "Subdomain prefix for the API Gateway custom domain (e.g., api -> api.prakriti.website)"
  type        = string
  default     = "api"
}
