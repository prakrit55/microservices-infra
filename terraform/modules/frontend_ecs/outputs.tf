output "frontend_service_name" {
  value = aws_ecs_service.frontend.name
}

output "frontend_target_group_arn" {
  value = aws_lb_target_group.frontend.arn
}
