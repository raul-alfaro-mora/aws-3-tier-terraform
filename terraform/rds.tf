# Subnets where RDS can place the primary and the standby
resource "aws_db_subnet_group" "db" {
  name = "portal-db-subnets"
  subnet_ids = [
    aws_subnet.data_1.id,
    aws_subnet.data_2.id
  ]
}

resource "aws_db_instance" "db" {
  identifier     = "portal-db" # must start with a letter
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = "db.t4g.micro"

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name                     = "wordpress"
  username                    = "admin"
  manage_master_user_password = true # RDS stores it in Secrets Manager

  multi_az                = true
  db_subnet_group_name    = aws_db_subnet_group.db.name
  vpc_security_group_ids  = [aws_security_group.db-sg.id]
  publicly_accessible     = false
  backup_retention_period = 30
  skip_final_snapshot     = true # demo only: lets terraform destroy work
}