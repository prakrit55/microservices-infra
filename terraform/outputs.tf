output "ecr_repository_url" {
  value = module.security.ecr_repository_url
}

# output "github_actions_role_arn" {
#   value = module.security.github_actions_role_arn
# }

output "ecs_task_execution_role_arn" {
  value = module.security.ecs_task_execution_role_arn
}

output "ecs_task_role_arn" {
  value = module.security.ecs_task_role_arn
}

output "db_password_parameter_arn" {
  value = module.security.db_password_parameter_arn
}

output "api_key_parameter_arn" {
  value = module.security.api_key_parameter_arn
}

output "alb_dns_name" {
  value = module.networking.alb_dns_name
}

output "alb_service_url" {
  value = "http://${module.networking.alb_dns_name}:${var.alb_port}"
}

output "ecs_cluster_name" {
  value = module.backend_microservices.ecs_cluster_name
}

output "codedeploy_app_name" {
  value = module.backend_microservices.codedeploy_app_name
}

output "catalog_codedeploy_deployment_group_name" {
  value = module.backend_microservices.catalog_codedeploy_deployment_group_name
}

output "orders_codedeploy_deployment_group_name" {
  value = module.backend_microservices.orders_codedeploy_deployment_group_name
}

output "frontend_codedeploy_deployment_group_name" {
  value = module.frontend_ecs.frontend_codedeploy_deployment_group_name
}

output "ecs_https_url" {
  value = "https://${module.dns.fqdn}"
}

output "acm_certificate_arn" {
  value = module.dns.acm_certificate_arn
}

output "private_subnet_ids" {
  value = module.networking.private_subnet_ids
}

output "internal_alb_dns_name" {
  value = module.networking.internal_alb_dns_name
}

output "api_gateway_endpoint" {
  value = module.apigateway.api_gateway_endpoint
}

output "api_https_url" {
  value = "https://${module.dns.api_fqdn}"
}

output "vpc_link_id" {
  value = module.apigateway.vpc_link_id
}

output "catalog_ecs_service_name" {
  value = module.backend_microservices.catalog_service_name
}

output "orders_ecs_service_name" {
  value = module.backend_microservices.orders_service_name
}

output "frontend_ecs_service_name" {
  value = module.frontend_ecs.frontend_service_name
}

output "vpc_endpoint_ids" {
  value = {
    ecr_api        = module.networking.vpc_endpoint_ecr_api_id
    ecr_dkr        = module.networking.vpc_endpoint_ecr_dkr_id
    logs           = module.networking.vpc_endpoint_logs_id
    s3             = module.networking.vpc_endpoint_s3_id
    secretsmanager = module.networking.vpc_endpoint_secretsmanager_id
    ssm            = module.networking.vpc_endpoint_ssm_id
  }
}

output "db_endpoint" {
  value = module.database.db_endpoint
}

output "db_master_user_secret_arn" {
  value = module.database.db_master_user_secret_arn
}
