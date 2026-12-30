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

resource "aws_vpc_security_group_ingress_rule" "alb-sg-https" {
  security_group_id = aws_security_group.alb-sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  ip_protocol = "tcp"
  to_port     = 443
}

resource "aws_vpc_security_group_egress_rule" "alb-sg-https" {
  security_group_id = aws_security_group.alb-sg.id

  referenced_security_group_id = aws_security_group.web-sg.id
  from_port                    = 80
  ip_protocol                  = "tcp"
  to_port                      = 80
}

#------------------
# db security group
#------------------

resource "aws_security_group" "db-sg" {
  name        = "${var.project_name}-db-sg"
  description = "Allow MySQL only from the web servers"
  vpc_id      = aws_vpc.web.id

  tags = {
    Name = "${var.project_name}-db-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "db-sg" {
  security_group_id            = aws_security_group.db-sg.id
  referenced_security_group_id = aws_security_group.web-sg.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}


#------------------
#efs security group
#------------------

resource "aws_security_group" "efs-sg" {
  name        = "${var.project_name}-efs-sg"
  description = "Allow NFS only from the web servers"
  vpc_id      = aws_vpc.web.id

  tags = {
    Name = "${var.project_name}-efs-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "efs-sg" {
  security_group_id            = aws_security_group.efs-sg.id
  referenced_security_group_id = aws_security_group.web-sg.id
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
}
resource "aws_vpc_security_group_ingress_rule" "alb-sg-http" {
  security_group_id = aws_security_group.alb-sg.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  ip_protocol = "tcp"
  to_port     = 80
}
