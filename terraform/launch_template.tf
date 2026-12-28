# Template the Auto Scaling group uses to create each web server

# Latest Amazon Linux 2023 AMI for ARM (Graviton), published by AWS in SSM
data "aws_ssm_parameter" "al2023_arm" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_launch_template" "web" {
  name          = "${var.project_name}-web-template"
  image_id      = data.aws_ssm_parameter.al2023_arm.insecure_value
  instance_type = "t4g.micro"

  vpc_security_group_ids = [aws_security_group.web-sg.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ssm_role.name
  }

  # Root disk
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 8
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # IMDSv2 only
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "${var.project_name}-web"
    }
  }

    user_data = base64encode(templatefile("${path.module}/user_data.sh.tftpl", {
    secret_arn = aws_db_instance.db.master_user_secret[0].secret_arn
    db_host    = aws_db_instance.db.address
    efs_id     = aws_efs_file_system.wp.id
    region     = var.aws_region
  }))
}