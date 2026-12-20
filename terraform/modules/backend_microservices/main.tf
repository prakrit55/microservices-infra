locals {
  is_blue_green = contains(["prod", "main"], lower(var.environment))
}

# -----------------------------------------------------------------------------
# ECS Cluster
# -----------------------------------------------------------------------------
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-${var.environment}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

# -----------------------------------------------------------------------------
# CloudWatch Log Groups (Shipped via CloudWatch Logs Interface VPC Endpoint)
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "catalog" {
  name              = "/ecs/${var.project_name}-${var.environment}-catalog"
  retention_in_days = 14
}

resource "aws_cloudwatch_log_group" "orders" {
  name              = "/ecs/${var.project_name}-${var.environment}-orders"
  retention_in_days = 14
}

resource "aws_iam_role_policy" "db_secret_access" {
  name = "${var.project_name}-${var.environment}-ecs-db-secret"
  role = var.ecs_task_execution_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadRDSMasterSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.db_master_user_secret_arn]
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# Backend ECS Task Definitions (Fargate, Private Subnets)
# -----------------------------------------------------------------------------
resource "aws_ecs_task_definition" "catalog" {
  family                   = "${var.project_name}-${var.environment}-catalog"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.catalog_cpu != "" ? var.catalog_cpu : var.task_cpu
  memory                   = var.catalog_memory != "" ? var.catalog_memory : var.task_memory
  execution_role_arn       = var.ecs_task_execution_role_arn
  task_role_arn            = var.ecs_task_role_arn

  container_definitions = jsonencode([
    {
      name      = "catalog-service"
      image     = var.catalog_image
      essential = true
      portMappings = [
        {
          containerPort = var.catalog_port
          hostPort      = var.catalog_port
          protocol      = "tcp"
        }
      ]
      environment = concat(
        [
          {
            name  = "PORT"
            value = tostring(var.catalog_port)
          },
          {
            name  = "ENVIRONMENT"
            value = var.environment
          }
        ],
        var.db_host != "" ? [
          {
            name  = "DB_HOST"
            value = var.db_host
          },
          {
            name  = "DB_PORT"
            value = tostring(var.db_port)
          },
          {
            name  = "DB_NAME"
            value = var.db_name
          }
        ] : []
      )
      secrets = concat(
        var.db_master_user_secret_arn != "" ? [
          {
            name      = "DB_SECRET_JSON"
            valueFrom = var.db_master_user_secret_arn
          }
        ] : [],
        var.api_key_parameter_arn != "" ? [
          {
            name      = "API_KEY"
            valueFrom = var.api_key_parameter_arn
          }
        ] : []
      )
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.catalog.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "catalog"
        }
      }
    }
  ])
}

resource "aws_ecs_task_definition" "orders" {
  family                   = "${var.project_name}-${var.environment}-orders"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.orders_cpu != "" ? var.orders_cpu : var.task_cpu
  memory                   = var.orders_memory != "" ? var.orders_memory : var.task_memory
  execution_role_arn       = var.ecs_task_execution_role_arn
  task_role_arn            = var.ecs_task_role_arn

  container_definitions = jsonencode([
    {
      name      = "orders-service"
      image     = var.orders_image
      essential = true
      portMappings = [
        {
          containerPort = var.orders_port
          hostPort      = var.orders_port
          protocol      = "tcp"
        }
      ]
      environment = concat(
        [
          {
            name  = "PORT"
            value = tostring(var.orders_port)
          },
          {
            name  = "ENVIRONMENT"
            value = var.environment
          }
        ],
        var.db_host != "" ? [
          {
            name  = "DB_HOST"
            value = var.db_host
          },
          {
            name  = "DB_PORT"
            value = tostring(var.db_port)
          },
          {
            name  = "DB_NAME"
            value = var.db_name
          }
        ] : []
      )
      secrets = concat(
        var.db_master_user_secret_arn != "" ? [
          {
            name      = "DB_SECRET_JSON"
            valueFrom = var.db_master_user_secret_arn
          }
        ] : [],
        var.api_key_parameter_arn != "" ? [
          {
            name      = "API_KEY"
            valueFrom = var.api_key_parameter_arn
          }
        ] : []
      )
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.orders.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "orders"
        }
      }
    }
  ])
}

# -----------------------------------------------------------------------------
# Backend ECS Services (Rolling for Dev, CodeDeploy Canary for Prod/Main)
# -----------------------------------------------------------------------------
resource "aws_ecs_service" "catalog" {
  name                               = "${var.project_name}-${var.environment}-catalog-svc"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.catalog.arn
  desired_count                      = coalesce(var.catalog_desired_count, var.desired_count)
  launch_type                        = "FARGATE"
  deployment_minimum_healthy_percent = local.is_blue_green ? null : 100
  deployment_maximum_percent         = local.is_blue_green ? null : 200

  deployment_controller {
    type = local.is_blue_green ? "CODE_DEPLOY" : "ECS"
  }

  dynamic "deployment_circuit_breaker" {
    for_each = local.is_blue_green ? [] : [1]
    content {
      enable   = true
      rollback = true
    }
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.backend_ecs_tasks_sg_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.catalog.arn
    container_name   = "catalog-service"
    container_port   = var.catalog_port
  }

  lifecycle {
    ignore_changes = [desired_count, task_definition, load_balancer]
  }

  depends_on = [aws_lb_listener_rule.catalog]
}

resource "aws_ecs_service" "orders" {
  name                               = "${var.project_name}-${var.environment}-orders-svc"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.orders.arn
  desired_count                      = coalesce(var.orders_desired_count, var.desired_count)
  launch_type                        = "FARGATE"
  deployment_minimum_healthy_percent = local.is_blue_green ? null : 100
  deployment_maximum_percent         = local.is_blue_green ? null : 200

  deployment_controller {
    type = local.is_blue_green ? "CODE_DEPLOY" : "ECS"
  }

  dynamic "deployment_circuit_breaker" {
    for_each = local.is_blue_green ? [] : [1]
    content {
      enable   = true
      rollback = true
    }
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.backend_ecs_tasks_sg_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.orders.arn
    container_name   = "orders-service"
    container_port   = var.orders_port
  }

  lifecycle {
    ignore_changes = [desired_count, task_definition, load_balancer]
  }

  depends_on = [aws_lb_listener_rule.orders]
}

# -----------------------------------------------------------------------------
# CodeDeploy (Canary Blue/Green for Prod/Main)
# -----------------------------------------------------------------------------
resource "aws_codedeploy_app" "ecs_app" {
  count = local.is_blue_green ? 1 : 0

  compute_platform = "ECS"
  name             = "${var.project_name}-${var.environment}-ecs-app"
}

resource "aws_codedeploy_deployment_group" "catalog" {
  count = local.is_blue_green ? 1 : 0

  app_name               = aws_codedeploy_app.ecs_app[0].name
  deployment_config_name = var.deployment_config_name
  deployment_group_name  = "${var.project_name}-${var.environment}-catalog-dg"
  service_role_arn       = var.codedeploy_role_arn

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_REQUEST"]
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout = "CONTINUE_DEPLOYMENT"
    }

    terminate_blue_instances_on_deployment_success {
      action                           = var.blue_termination_action
      termination_wait_time_in_minutes = var.blue_termination_action == "TERMINATE" ? var.blue_termination_wait_minutes : null
    }
  }

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  ecs_service {
    cluster_name = aws_ecs_cluster.main.name
    service_name = aws_ecs_service.catalog.name
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route {
        listener_arns = [aws_lb_listener.internal_http.arn]
      }

      test_traffic_route {
        listener_arns = [aws_lb_listener.internal_test[0].arn]
      }

      target_group {
        name = aws_lb_target_group.catalog.name
      }

      target_group {
        name = aws_lb_target_group.catalog_green[0].name
      }
    }
  }
}

resource "aws_codedeploy_deployment_group" "orders" {
  count = local.is_blue_green ? 1 : 0

  app_name               = aws_codedeploy_app.ecs_app[0].name
  deployment_config_name = var.deployment_config_name
  deployment_group_name  = "${var.project_name}-${var.environment}-orders-dg"
  service_role_arn       = var.codedeploy_role_arn

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_REQUEST"]
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout = "CONTINUE_DEPLOYMENT"
    }

    terminate_blue_instances_on_deployment_success {
      action                           = var.blue_termination_action
      termination_wait_time_in_minutes = var.blue_termination_action == "TERMINATE" ? var.blue_termination_wait_minutes : null
    }
  }

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  ecs_service {
    cluster_name = aws_ecs_cluster.main.name
    service_name = aws_ecs_service.orders.name
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route {
        listener_arns = [aws_lb_listener.internal_http.arn]
      }

      test_traffic_route {
        listener_arns = [aws_lb_listener.internal_test[0].arn]
      }

      target_group {
        name = aws_lb_target_group.orders.name
      }

      target_group {
        name = aws_lb_target_group.orders_green[0].name
      }
    }
  }
}
