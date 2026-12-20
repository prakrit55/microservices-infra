output "ecs_cluster_id" {
  value = aws_ecs_cluster.main.id
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "internal_alb_listener_arn" {
  description = "ARN of the Internal ALB HTTP listener"
  value       = aws_lb_listener.internal_http.arn
}

output "catalog_service_name" {
  value = aws_ecs_service.catalog.name
}

output "orders_service_name" {
  value = aws_ecs_service.orders.name
}

output "codedeploy_app_name" {
  value = try(aws_codedeploy_app.ecs_app[0].name, "")
}

output "catalog_codedeploy_deployment_group_name" {
  value = try(aws_codedeploy_deployment_group.catalog[0].deployment_group_name, "")
}

output "orders_codedeploy_deployment_group_name" {
  value = try(aws_codedeploy_deployment_group.orders[0].deployment_group_name, "")
}
