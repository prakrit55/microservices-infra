# -----------------------------------------------------------------------------
# API Gateway v2 (HTTP API) + VPC Link -> Internal ALB
# -----------------------------------------------------------------------------
resource "aws_apigatewayv2_api" "backend" {
  name          = "${var.project_name}-${var.environment}-backend-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "PATCH", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization"]
  }
}

resource "aws_apigatewayv2_vpc_link" "backend" {
  name               = "${var.project_name}-${var.environment}-vpc-link"
  subnet_ids         = var.private_subnet_ids
  security_group_ids = [var.vpc_link_sg_id]
}

resource "aws_apigatewayv2_integration" "internal_alb" {
  api_id             = aws_apigatewayv2_api.backend.id
  integration_type   = "HTTP_PROXY"
  integration_method = "ANY"
  connection_type    = "VPC_LINK"
  connection_id      = aws_apigatewayv2_vpc_link.backend.id
  integration_uri    = var.internal_alb_listener_arn

  payload_format_version = "1.0"
}

resource "aws_apigatewayv2_route" "catalog_root" {
  api_id    = aws_apigatewayv2_api.backend.id
  route_key = "ANY /api/catalog"
  target    = "integrations/${aws_apigatewayv2_integration.internal_alb.id}"
}

resource "aws_apigatewayv2_route" "catalog_proxy" {
  api_id    = aws_apigatewayv2_api.backend.id
  route_key = "ANY /api/catalog/{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.internal_alb.id}"
}

resource "aws_apigatewayv2_route" "orders_root" {
  api_id    = aws_apigatewayv2_api.backend.id
  route_key = "ANY /api/orders"
  target    = "integrations/${aws_apigatewayv2_integration.internal_alb.id}"
}

resource "aws_apigatewayv2_route" "orders_proxy" {
  api_id    = aws_apigatewayv2_api.backend.id
  route_key = "ANY /api/orders/{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.internal_alb.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.backend.id
  name        = "$default"
  auto_deploy = true
}

resource "aws_apigatewayv2_api_mapping" "backend" {
  api_id      = aws_apigatewayv2_api.backend.id
  domain_name = var.api_domain_name
  stage       = aws_apigatewayv2_stage.default.id
}
