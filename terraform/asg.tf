# Keeps the web servers running, spread across both AZs
resource "aws_autoscaling_group" "web" {
  name     = "${var.project_name}-web-asg"
  min_size = 2
  max_size = 4

  # Private subnets (IDs)
  vpc_zone_identifier = [
    aws_subnet.private_1.id,
    aws_subnet.private_2.id
  ]

  # Registers the servers in the load balancer
  target_group_arns = [
    aws_lb_target_group.alb-tg.id
  ]

  # Also replace servers when the ALB health check fails
  health_check_type         = "ELB"
  health_check_grace_period = 600

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  # Servers need the NAT route, the shared disk and the secret at boot  

  depends_on = [
    aws_route_table_association.private_1,
    aws_route_table_association.private_2,
    aws_efs_mount_target.az_1,
    aws_efs_mount_target.az_2,
    aws_iam_role_policy.db_secret
  ]
  # Replace the servers when the template changes
  instance_refresh {
    strategy = "Rolling"
    preferences {
      instance_warmup = 300
    }
  }
}



# Adds or removes servers to keep average CPU around 50%
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.project_name}-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 50
  }
}