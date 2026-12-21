provider "aws" {
  region = var.aws_region

  # Tags added automatically to every resource
  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}
