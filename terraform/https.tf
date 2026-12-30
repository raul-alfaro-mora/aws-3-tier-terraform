variable "portal_domain" {
  description = "Address of the portal, same as in bootstrap"
  type        = string
}

# Created in bootstrap/, here we only read it
data "aws_route53_zone" "portal" {
  name = var.portal_domain
}

resource "aws_acm_certificate" "portal" {
  domain_name       = var.portal_domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# Proves to AWS that the domain is mine
resource "aws_route53_record" "cert_validation" {
  zone_id = data.aws_route53_zone.portal.id
  name    = one(aws_acm_certificate.portal.domain_validation_options).resource_record_name
  type    = one(aws_acm_certificate.portal.domain_validation_options).resource_record_type
  records = [one(aws_acm_certificate.portal.domain_validation_options).resource_record_value]
  ttl     = 60
}

# Waits until AWS has issued the certificate
resource "aws_acm_certificate_validation" "portal" {
  certificate_arn         = aws_acm_certificate.portal.arn
  validation_record_fqdns = [aws_route53_record.cert_validation.fqdn]
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.portal.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb-tg.arn
  }
}

# portal.raulalfaro.com -> load balancer
resource "aws_route53_record" "portal" {
  zone_id = data.aws_route53_zone.portal.id
  name    = var.portal_domain
  type    = "A"

  alias {
    name                   = aws_lb.alb.dns_name
    zone_id                = aws_lb.alb.zone_id
    evaluate_target_health = false
  }
}