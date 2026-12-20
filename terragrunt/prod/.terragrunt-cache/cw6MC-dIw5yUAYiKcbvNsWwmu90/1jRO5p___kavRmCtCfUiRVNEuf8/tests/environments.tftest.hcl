mock_provider "aws" {}
mock_provider "tls" {}

override_data {
  target = module.networking.data.aws_availability_zones.available
  values = {
    names = ["us-east-1a", "us-east-1b"]
  }
}

override_data {
  target = module.networking.data.aws_vpc.existing
  values = {
    id         = "vpc-048ba1bc4b6c6e43c"
    cidr_block = "10.0.0.0/16"
  }
}

override_data {
  target = module.security.data.aws_ecr_repository.existing
  values = {
    name           = "enterprise-repo"
    repository_url = "271643857832.dkr.ecr.us-east-1.amazonaws.com/enterprise-repo"
    arn            = "arn:aws:ecr:us-east-1:271643857832:repository/enterprise-repo"
  }
}

run "dev_rolling_plan" {
  command = plan

  variables {
    aws_region               = "us-east-1"
    project_name             = "enterprise"
    environment              = "dev"
    github_repository        = "prakrit55/microservices-infra"
    container_port           = 8080
    ecr_repository_name      = "enterprise-repo"
    vpc_id                   = "vpc-048ba1bc4b6c6e43c"
    internet_gateway_id      = "igw-0fa5d87c44372663f"
    public_subnet_cidrs      = ["10.0.1.0/24", "10.0.2.0/24"]
    desired_count            = 1
    network_mode             = "awsvpc"
    requires_compatibilities = ["FARGATE"]
    task_cpu                 = "256"
    task_memory              = "512"
    alb_port                 = 8081
    container_environment    = "development"
    ssm_parameter_prefix     = "/enterprise/dev"
  }

  assert {
    condition     = output.ecs_cluster_name == "enterprise-dev-cluster"
    error_message = "Dev ECS cluster name must be enterprise-dev-cluster"
  }

  assert {
    condition     = output.codedeploy_app_name == ""
    error_message = "Dev environment must use Rolling updates (no CodeDeploy app)"
  }

  assert {
    condition     = output.catalog_ecs_service_name == "enterprise-dev-catalog-svc"
    error_message = "Catalog ECS service name must be enterprise-dev-catalog-svc"
  }

  assert {
    condition     = output.orders_ecs_service_name == "enterprise-dev-orders-svc"
    error_message = "Orders ECS service name must be enterprise-dev-orders-svc"
  }

  assert {
    condition     = output.frontend_ecs_service_name == "enterprise-dev-frontend-svc"
    error_message = "Frontend ECS service name must be enterprise-dev-frontend-svc"
  }
}

run "prod_blue_green_plan" {
  command = plan

  variables {
    aws_region               = "us-east-1"
    project_name             = "enterprise"
    environment              = "prod"
    github_repository        = "prakrit55/microservices-infra"
    container_port           = 8080
    deployment_config_name   = "CodeDeployDefault.ECSCanary10Percent5Minutes"
    ecr_repository_name      = "enterprise-repo"
    vpc_id                   = "vpc-048ba1bc4b6c6e43c"
    internet_gateway_id      = "igw-0fa5d87c44372663f"
    public_subnet_cidrs      = ["10.0.3.0/24", "10.0.4.0/24"]
    desired_count            = 2
    network_mode             = "awsvpc"
    requires_compatibilities = ["FARGATE"]
    task_cpu                 = "256"
    task_memory              = "512"
    alb_port                 = 80
    alb_test_port            = 8080
    container_environment    = "production"
    ssm_parameter_prefix     = "/enterprise/prod"
  }

  assert {
    condition     = output.ecs_cluster_name == "enterprise-prod-cluster"
    error_message = "Prod ECS cluster name must be enterprise-prod-cluster"
  }

  assert {
    condition     = output.codedeploy_app_name == "enterprise-prod-ecs-app"
    error_message = "Prod environment must create CodeDeploy Blue/Green app"
  }

  assert {
    condition     = output.catalog_codedeploy_deployment_group_name == "enterprise-prod-catalog-dg"
    error_message = "Prod environment must create Catalog CodeDeploy deployment group"
  }

  assert {
    condition     = output.orders_codedeploy_deployment_group_name == "enterprise-prod-orders-dg"
    error_message = "Prod environment must create Orders CodeDeploy deployment group"
  }

  assert {
    condition     = output.frontend_codedeploy_deployment_group_name == "enterprise-prod-frontend-dg"
    error_message = "Prod environment must create Frontend CodeDeploy deployment group"
  }
}
