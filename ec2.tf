# Latest Amazon Linux 2023 AMI for ARM (Graviton), published by AWS in SSM
data "aws_ssm_parameter" "al2023_arm" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_instance" "test_ec2" {
  ami           = data.aws_ssm_parameter.al2023_arm.insecure_value
  instance_type = "t4g.micro"

  tags = {
    Name = "${var.project_name}-test_ec2"
  }

  root_block_device {
    volume_size           = 8
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  subnet_id = aws_subnet.public_1.id

  vpc_security_group_ids = [aws_security_group.web-sg.id]

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }
  iam_instance_profile = aws_iam_instance_profile.ssm_role.name

  user_data = file("${path.module}/user_data.sh")

}
