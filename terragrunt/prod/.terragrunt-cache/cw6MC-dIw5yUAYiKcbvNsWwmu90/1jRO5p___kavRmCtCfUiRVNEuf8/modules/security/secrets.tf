# -----------------------------------------------------------------------------
# AWS SSM Parameter Store (SecureString): Application Secrets
# -----------------------------------------------------------------------------
locals {
  ssm_prefix = var.ssm_parameter_prefix != "" ? var.ssm_parameter_prefix : "/${var.project_name}/${var.environment}"
}

resource "aws_ssm_parameter" "db_password" {
  name        = "${local.ssm_prefix}/DB_PASSWORD"
  description = "Database password for ${var.project_name} ECS tasks"
  type        = "SecureString"
  value       = "REPLACE_ME"

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "api_key" {
  name        = "${local.ssm_prefix}/API_KEY"
  description = "API key for ${var.project_name} ECS tasks"
  type        = "SecureString"
  value       = "REPLACE_ME"

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_iam_role_policy" "ecs_secrets_access" {
  name = "${var.project_name}-${var.environment}-ecs-ssm-policy"
  role = aws_iam_role.ecs_task_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadAppParameters"
        Effect = "Allow"
        Action = [
          "ssm:GetParameters",
          "ssm:GetParameter"
        ]
        Resource = [
          aws_ssm_parameter.db_password.arn,
          aws_ssm_parameter.api_key.arn
        ]
      }
    ]
  })
}
