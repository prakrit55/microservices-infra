locals {
  is_prod = contains(["prod", "main"], lower(var.environment))
}

# -----------------------------------------------------------------------------
# RDS PostgreSQL (Private Subnets, Encrypted, RDS-Managed Secret & Rotation)
# -----------------------------------------------------------------------------
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-${var.environment}-db-subnets"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.project_name}-${var.environment}-db-subnets"
  }
}

resource "aws_db_instance" "main" {
  identifier     = "${var.project_name}-${var.environment}-postgres"
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name                     = var.db_name
  username                    = var.db_username
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.rds_sg_id]
  publicly_accessible    = false
  multi_az               = local.is_prod

  backup_retention_period   = local.is_prod ? 7 : 1
  deletion_protection       = local.is_prod
  skip_final_snapshot       = !local.is_prod
  final_snapshot_identifier = local.is_prod ? "${var.project_name}-${var.environment}-postgres-final" : null

  tags = {
    Name = "${var.project_name}-${var.environment}-postgres"
  }
}

# AWS-managed rotation schedule (no Lambda required when manage_master_user_password = true)
resource "aws_secretsmanager_secret_rotation" "db_master" {
  secret_id = aws_db_instance.main.master_user_secret[0].secret_arn

  rotation_rules {
    automatically_after_days = var.rotation_days
  }
}
