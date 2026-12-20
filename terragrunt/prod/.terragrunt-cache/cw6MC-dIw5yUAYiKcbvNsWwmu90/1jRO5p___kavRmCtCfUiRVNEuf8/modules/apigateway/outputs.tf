output "api_gateway_id" {
  description = "ID of the HTTP API Gateway"
  value       = aws_apigatewayv2_api.backend.id
}

output "api_gateway_endpoint" {
  description = "Public HTTP API Gateway URL fronting the private Internal ALB via VPC Link"
  value       = aws_apigatewayv2_api.backend.api_endpoint
}

output "vpc_link_id" {
  description = "ID of the API Gateway v2 VPC Link"
  value       = aws_apigatewayv2_vpc_link.backend.id
}
