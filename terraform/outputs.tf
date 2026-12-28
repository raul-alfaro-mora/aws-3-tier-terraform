output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.web.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = [aws_subnet.public_1.id, aws_subnet.public_2.id]
}


output "alb_dns_name" {
  description = "Public address of the load balancer"
  value       = aws_lb.alb.dns_name
}