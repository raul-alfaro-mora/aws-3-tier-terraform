# Shared disk for the WordPress files (photos, themes, plugins)
resource "aws_efs_file_system" "wp" {
  encrypted = true

  tags = {
    Name = "${var.project_name}-efs"
  }
}

# One mount target per AZ, so each server connects within its own AZ
resource "aws_efs_mount_target" "az_1" {
  file_system_id  = aws_efs_file_system.wp.id
  subnet_id       = aws_subnet.private_1.id
  security_groups = [aws_security_group.efs-sg.id]
}

resource "aws_efs_mount_target" "az_2" {
  file_system_id  = aws_efs_file_system.wp.id
  subnet_id       = aws_subnet.private_2.id
  security_groups = [aws_security_group.efs-sg.id]
}