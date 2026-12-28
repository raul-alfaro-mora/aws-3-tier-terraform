resource "aws_iam_role" "ssm_role" {
  name = "${var.project_name}-ssm_role"


  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    name = "${var.project_name}-ssm_role"
  }
}

resource "aws_iam_role_policy_attachment" "ssm_role" {
  role       = aws_iam_role.ssm_role.id
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_role" {
  name = "${var.project_name}-test_ec2"
  role = aws_iam_role.ssm_role.id
}

# Let the web servers read the database password, and only that secret
resource "aws_iam_role_policy" "db_secret" {
  name = "${var.project_name}-read-db-secret"
  role = aws_iam_role.ssm_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", 
                    "secretsmanager:DescribeSecret"]
        Resource = aws_db_instance.db.master_user_secret[0].secret_arn
      },
    ]
  })
}