# Daily copy of the shared disk (photos, themes, plugins), here and in Ireland

# 1. WHERE: one vault in each region
resource "aws_backup_vault" "main" {
  name          = "${var.project_name}-backups"
  force_destroy = true # demo only: lets terraform destroy work
}

resource "aws_backup_vault" "dr" {
  region        = "eu-west-1"
  name          = "${var.project_name}-backups-dr"
  force_destroy = true # demo only: lets terraform destroy work
}

# 2. WHEN, for how long, and where the second copy goes
resource "aws_backup_plan" "efs" {
  name = "${var.project_name}-shared-disk"

  rule {
    rule_name         = "daily"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 3 * * ? *)" # UTC

    lifecycle {
      delete_after = 30
    }

    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn

      lifecycle {
        delete_after = 30
      }
    }
  }
}

# 3. WHAT gets copied
resource "aws_backup_selection" "efs" {
  name         = "shared-disk"
  plan_id      = aws_backup_plan.efs.id
  iam_role_arn = aws_iam_role.backup.arn
  resources    = [aws_efs_file_system.wp.arn]
}

