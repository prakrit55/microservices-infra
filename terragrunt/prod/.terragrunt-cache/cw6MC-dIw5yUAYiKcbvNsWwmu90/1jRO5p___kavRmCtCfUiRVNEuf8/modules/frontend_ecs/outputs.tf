output "frontend_service_name" {
  value = aws_ecs_service.frontend.name
}

output "frontend_target_group_arn" {
  value = aws_lb_target_group.frontend.arn
}

output "frontend_codedeploy_deployment_group_name" {
  value = try(aws_codedeploy_deployment_group.frontend[0].deployment_group_name, "")
}
