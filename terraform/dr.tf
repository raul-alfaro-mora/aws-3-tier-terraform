# Disaster recovery: copy the database backups to another region

# Encryption keys belong to one region, so Ireland needs its own
resource "aws_kms_key" "dr" {
  region                  = "eu-west-1"
  description             = "Encrypts the database backups in Ireland"
  enable_key_rotation     = true
  deletion_window_in_days = 7
}

resource "aws_db_instance_automated_backups_replication" "db" {
  region                 = "eu-west-1"
  source_db_instance_arn = aws_db_instance.db.arn
  kms_key_id             = aws_kms_key.dr.arn
  retention_period       = 30
}