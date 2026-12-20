# -----------------------------------------------------------------------------
# Internal ALB Target Groups & Path-Based Listener Rules
# -----------------------------------------------------------------------------
resource "aws_lb_target_group" "catalog" {
  name        = "${var.project_name}-${var.environment}-cat-tg"
  port        = var.catalog_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/api/catalog/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "catalog_green" {
  count = local.is_blue_green ? 1 : 0

  name        = "${var.project_name}-${var.environment}-cat-tg-g"
  port        = var.catalog_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/api/catalog/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "orders" {
  name        = "${var.project_name}-${var.environment}-ord-tg"
  port        = var.orders_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/api/orders/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "orders_green" {
  count = local.is_blue_green ? 1 : 0

  name        = "${var.project_name}-${var.environment}-ord-tg-g"
  port        = var.orders_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/api/orders/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_listener" "internal_http" {
  load_balancer_arn = var.internal_alb_arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "application/json"
      message_body = "{\"error\":\"route not found\"}"
      status_code  = "404"
    }
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener" "internal_test" {
  count = local.is_blue_green ? 1 : 0

  load_balancer_arn = var.internal_alb_arn
  port              = var.alb_test_port
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "application/json"
      message_body = "{\"error\":\"route not found\"}"
      status_code  = "404"
    }
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener_rule" "catalog" {
  listener_arn = aws_lb_listener.internal_http.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.catalog.arn
  }

  condition {
    path_pattern {
      values = ["/api/catalog", "/api/catalog/*"]
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}

resource "aws_lb_listener_rule" "catalog_test" {
  count = local.is_blue_green ? 1 : 0

  listener_arn = aws_lb_listener.internal_test[0].arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.catalog_green[0].arn
  }

  condition {
    path_pattern {
      values = ["/api/catalog", "/api/catalog/*"]
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}

resource "aws_lb_listener_rule" "orders" {
  listener_arn = aws_lb_listener.internal_http.arn
  priority     = 110

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.orders.arn
  }

  condition {
    path_pattern {
      values = ["/api/orders", "/api/orders/*"]
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}

resource "aws_lb_listener_rule" "orders_test" {
  count = local.is_blue_green ? 1 : 0

  listener_arn = aws_lb_listener.internal_test[0].arn
  priority     = 110

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.orders_green[0].arn
  }

  condition {
    path_pattern {
      values = ["/api/orders", "/api/orders/*"]
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}
