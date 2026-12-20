locals {
  is_blue_green = contains(["prod", "main"], lower(var.environment))
}

# -----------------------------------------------------------------------------
# CloudWatch Log Group for Frontend ECS Service
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "frontend" {
  name              = "/ecs/${var.project_name}-${var.environment}-frontend"
  retention_in_days = 14
}

# -----------------------------------------------------------------------------
# Public ALB Target Groups (Blue & Green) & Listeners (HTTP, HTTPS, Test)
# -----------------------------------------------------------------------------
resource "aws_lb_target_group" "frontend" {
  name        = "${var.project_name}-${var.environment}-fe-tg"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "frontend_green" {
  count = local.is_blue_green ? 1 : 0

  name        = "${var.project_name}-${var.environment}-fe-tg-g"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = var.alb_arn
  port              = var.alb_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = var.alb_arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener" "test_http" {
  count = local.is_blue_green ? 1 : 0

  load_balancer_arn = var.alb_arn
  port              = var.alb_test_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend_green[0].arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

# -----------------------------------------------------------------------------
# Frontend ECS Task Definition & Service (Rolling Dev, CodeDeploy Blue/Green Prod)
# -----------------------------------------------------------------------------
resource "aws_ecs_task_definition" "frontend" {
  family                   = "${var.project_name}-${var.environment}-frontend"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = var.ecs_task_execution_role_arn
  task_role_arn            = var.ecs_task_role_arn

  container_definitions = jsonencode([
    {
      name      = "frontend-service"
      image     = var.frontend_image
      essential = true
      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]
      environment = [
        {
          name  = "PORT"
          value = tostring(var.container_port)
        },
        {
          name  = "ENVIRONMENT"
          value = var.environment
        },
        {
          name  = "API_GATEWAY_URL"
          value = var.api_gateway_url
        },
        {
          name  = "CATALOG_SERVICE_URL"
          value = var.api_gateway_url
        },
        {
          name  = "ORDERS_SERVICE_URL"
          value = var.api_gateway_url
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.frontend.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "frontend"
        }
      }
      healthCheck = {
        command     = ["CMD", "/app/frontend-service", "-healthcheck"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 10
      }
    }
  ])
}

resource "aws_ecs_service" "frontend" {
  name                               = "${var.project_name}-${var.environment}-frontend-svc"
  cluster                            = var.ecs_cluster_id
  task_definition                    = aws_ecs_task_definition.frontend.arn
  desired_count                      = var.desired_count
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
    subnets          = var.public_subnet_ids
    security_groups  = [var.ecs_tasks_sg_id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.frontend.arn
    container_name   = "frontend-service"
    container_port   = var.container_port
  }

  lifecycle {
    ignore_changes = [desired_count, task_definition, load_balancer]
  }

  depends_on = [aws_lb_listener.http, aws_lb_listener.https]
}

# -----------------------------------------------------------------------------
# CodeDeploy Deployment Group for Frontend (Prod/Main Blue/Green)
# -----------------------------------------------------------------------------
resource "aws_codedeploy_deployment_group" "frontend" {
  count = local.is_blue_green ? 1 : 0

  app_name               = var.codedeploy_app_name
  deployment_config_name = var.deployment_config_name
  deployment_group_name  = "${var.project_name}-${var.environment}-frontend-dg"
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
    cluster_name = "${var.project_name}-${var.environment}-cluster"
    service_name = aws_ecs_service.frontend.name
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route {
        listener_arns = [aws_lb_listener.https.arn]
      }

      test_traffic_route {
        listener_arns = [aws_lb_listener.test_http[0].arn]
      }

      target_group {
        name = aws_lb_target_group.frontend.name
      }

      target_group {
        name = aws_lb_target_group.frontend_green[0].name
      }
    }
  }
}
