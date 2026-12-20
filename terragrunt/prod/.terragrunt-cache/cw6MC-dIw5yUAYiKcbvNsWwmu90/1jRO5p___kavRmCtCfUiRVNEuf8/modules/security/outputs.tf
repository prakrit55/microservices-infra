output "ecr_repository_url" {
  value = local.ecr_repository_url
}

output "ecr_repository_arn" {
  value = local.ecr_repository_arn
}

output "codedeploy_role_arn" {
  value = aws_iam_role.codedeploy_role.arn
}

output "ecs_task_execution_role_arn" {
  value = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_task_execution_role_name" {
  value = aws_iam_role.ecs_task_execution_role.name
}

output "ecs_task_role_arn" {
  value = aws_iam_role.ecs_task_role.arn
}

# output "github_actions_role_arn" {
#   value = aws_iam_role.github_actions_role.arn
# }

output "db_password_parameter_arn" {
  value = aws_ssm_parameter.db_password.arn
}

output "api_key_parameter_arn" {
  value = aws_ssm_parameter.api_key.arn
}
