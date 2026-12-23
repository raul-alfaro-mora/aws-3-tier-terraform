# ------------------
# web security group
# ------------------

resource "aws_security_group" "web-sg" {
  name        = "${var.project_name}-web-sg"
  description = "Allow inbound traffic only from ALB security group"
  vpc_id      = aws_vpc.web.id
  tags = {
    Name = "${var.project_name}-web-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web-sg" {
  security_group_id = aws_security_group.web-sg.id

  referenced_security_group_id = aws_security_group.alb-sg.id
  from_port                    = 80
  ip_protocol                  = "tcp"
  to_port                      = 80
}

resource "aws_vpc_security_group_egress_rule" "web-sg" {
  security_group_id = aws_security_group.web-sg.id

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}

# ------------------
# alb security group
# ------------------

resource "aws_security_group" "alb-sg" {
  name        = "${var.project_name}-alb-sg"
  description = "Allow inbound traffic on port 80"
  vpc_id      = aws_vpc.web.id
  tags = {
    Name = "${var.project_name}-alb-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb-sg-http" {
  security_group_id = aws_security_group.alb-sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  ip_protocol = "tcp"
  to_port     = 80
}

resource "aws_vpc_security_group_egress_rule" "alb-sg-http" {
  security_group_id = aws_security_group.alb-sg.id

  referenced_security_group_id = aws_security_group.web-sg.id
  from_port                    = 80
  ip_protocol                  = "tcp"
  to_port                      = 80
}