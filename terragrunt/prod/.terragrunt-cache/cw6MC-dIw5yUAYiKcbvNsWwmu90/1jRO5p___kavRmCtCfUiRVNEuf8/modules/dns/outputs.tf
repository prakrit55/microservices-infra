output "fqdn" {
  value = local.fqdn
}

output "acm_certificate_arn" {
  value = aws_acm_certificate_validation.cert.certificate_arn
}

output "route53_zone_id" {
  value = local.zone_id
}

output "api_fqdn" {
  value = aws_apigatewayv2_domain_name.api.domain_name
}
