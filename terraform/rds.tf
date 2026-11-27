resource "aws_db_subnet_group" "ledger" {
  name       = "ledgerline-db-${var.environment}"
  subnet_ids = var.private_subnet_ids
}

resource "aws_security_group" "ledger_db" {
  name        = "ledgerline-db-${var.environment}"
  description = "Ledger database: allow PostgreSQL from EKS worker nodes only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from EKS worker nodes"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.eks_node_security_group_id]
  }
}

resource "aws_db_parameter_group" "ledger" {
  name   = "ledgerline-db-${var.environment}"
  family = "postgres16"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }
}

resource "aws_cloudwatch_log_group" "ledger" {
  for_each = toset(["postgresql", "upgrade"])

  name              = "/aws/rds/instance/ledgerline-db-${var.environment}/${each.value}"
  retention_in_days = 400
  kms_key_id        = aws_kms_key.operations.arn
}

resource "aws_iam_role" "rds_monitoring" {
  name = "ledgerline-db-monitoring-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

resource "aws_db_instance" "ledger" {
  identifier     = "ledgerline-db-${var.environment}"
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.db_instance_class

  allocated_storage     = 200
  max_allocated_storage = 1000
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name                             = "ledger"
  username                            = "ledger_admin"
  manage_master_user_password         = true
  iam_database_authentication_enabled = true
  parameter_group_name                = aws_db_parameter_group.ledger.name

  db_subnet_group_name   = aws_db_subnet_group.ledger.name
  vpc_security_group_ids = [aws_security_group.ledger_db.id]
  publicly_accessible    = false
  multi_az               = true

  backup_retention_period    = 35
  delete_automated_backups   = false
  copy_tags_to_snapshot      = true
  auto_minor_version_upgrade = true
  deletion_protection        = true
  skip_final_snapshot        = false
  final_snapshot_identifier  = "ledgerline-db-${var.environment}-final"

  enabled_cloudwatch_logs_exports       = ["postgresql", "upgrade"]
  performance_insights_enabled          = true
  performance_insights_retention_period = 7
  monitoring_interval                   = 60
  monitoring_role_arn                   = aws_iam_role.rds_monitoring.arn

  depends_on = [
    aws_cloudwatch_log_group.ledger,
    aws_iam_role_policy_attachment.rds_monitoring,
  ]
}
