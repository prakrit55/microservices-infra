# -----------------------------------------------------------------------------
# Prod Environment (CodeDeploy Canary Blue/Green, prakriti.website)
# -----------------------------------------------------------------------------
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../terraform"
}

inputs = {
  environment          = "prod"
  create_oidc_provider = false

  deployment_config_name        = "CodeDeployDefault.ECSCanary10Percent5Minutes"
  blue_termination_action       = "TERMINATE"
  blue_termination_wait_minutes = 1440

  public_subnet_cidrs  = ["10.0.3.0/24", "10.0.4.0/24"]
  private_subnet_cidrs = ["10.0.12.0/24", "10.0.13.0/24"]

  desired_count         = 2
  alb_port              = 80
  alb_test_port         = 8080
  container_environment = "production"
  ssm_parameter_prefix  = "/enterprise/prod"
  subdomain             = ""

  # Per-Service ECS Resources
  frontend_cpu           = "256"
  frontend_memory        = "512"
  frontend_desired_count = 2
  frontend_image         = "public.ecr.aws/nginx/nginx:alpine"

  catalog_port          = 8081
  catalog_cpu           = "256"
  catalog_memory        = "512"
  catalog_desired_count = 2
  catalog_image         = "public.ecr.aws/nginx/nginx:alpine"

  orders_port          = 8082
  orders_cpu           = "512"
  orders_memory        = "1024"
  orders_desired_count = 2
  orders_image         = "public.ecr.aws/nginx/nginx:alpine"
}
