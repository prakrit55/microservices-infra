locals {
  fqdn     = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}" : var.domain_name
  api_fqdn = "${var.api_subdomain}.${var.domain_name}"
  zone_id  = var.route53_zone_id != "" ? var.route53_zone_id : data.aws_route53_zone.main[0].zone_id
}

data "aws_route53_zone" "main" {
  count = var.route53_zone_id == "" ? 1 : 0

  name         = var.domain_name
  private_zone = false
}

# -----------------------------------------------------------------------------
# ACM Certificate & DNS Validation
# -----------------------------------------------------------------------------
resource "aws_acm_certificate" "cert" {
  domain_name               = "*.${var.domain_name}"
  subject_alternative_names = [var.domain_name]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "wildcard.${var.domain_name}"
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = toset(["*.${var.domain_name}", var.domain_name])

  allow_overwrite = true
  name            = one([for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.resource_record_name if dvo.domain_name == each.key])
  records         = [one([for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.resource_record_value if dvo.domain_name == each.key])]
  ttl             = 60
  type            = one([for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.resource_record_type if dvo.domain_name == each.key])
  zone_id         = local.zone_id
}

resource "aws_acm_certificate_validation" "cert" {
  certificate_arn         = aws_acm_certificate.cert.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# -----------------------------------------------------------------------------
# Route 53 Alias Record -> Public Frontend ALB
# -----------------------------------------------------------------------------
resource "aws_route53_record" "alb_alias" {
  zone_id = local.zone_id
  name    = local.fqdn
  type    = "A"

  alias {
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
    evaluate_target_health = true
  }
}

# -----------------------------------------------------------------------------
# API Gateway Custom Domain & Route 53 Alias Record (api.prakriti.website)
# -----------------------------------------------------------------------------
resource "aws_apigatewayv2_domain_name" "api" {
  domain_name = local.api_fqdn

  domain_name_configuration {
    certificate_arn = aws_acm_certificate_validation.cert.certificate_arn
    endpoint_type   = "REGIONAL"
    security_policy = "TLS_1_2"
  }
}

resource "aws_route53_record" "api_alias" {
  zone_id = local.zone_id
  name    = aws_apigatewayv2_domain_name.api.domain_name
  type    = "A"

  alias {
    name                   = aws_apigatewayv2_domain_name.api.domain_name_configuration[0].target_domain_name
    zone_id                = aws_apigatewayv2_domain_name.api.domain_name_configuration[0].hosted_zone_id
    evaluate_target_health = false
  }
}
