variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "github_repository" {
  description = "GitHub repository in 'owner/repo' format"
  type        = string
}

variable "ssm_parameter_prefix" {
  description = "Optional custom prefix for SSM Parameter Store parameters"
  type        = string
  default     = ""
}

variable "ecr_repository_name" {
  description = "Name of the manually created ECR repository (defaults to <project_name>-repo if empty)"
  type        = string
  default     = ""
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider (set true in first env, false in others to reuse it)"
  type        = bool
  default     = true
}
