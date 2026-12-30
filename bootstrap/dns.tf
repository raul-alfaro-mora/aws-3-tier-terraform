variable "portal_domain" {
  description = "Address of the portal, for example portal.example.com"
  type        = string
}

resource "aws_route53_zone" "portal" {
  name = var.portal_domain

  lifecycle {
    prevent_destroy = true
  }
}

output "name_servers" {
  description = "Copy these four into the DNS of the main domain, as NS records"
  value       = aws_route53_zone.portal.name_servers
}