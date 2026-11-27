data "aws_caller_identity" "current" {}

locals {
  account_root = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

# Customer statements (primary bucket)
resource "aws_kms_key" "statements" {
  description             = "Encrypts customer statements in S3"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AccountAdministration"
      Effect    = "Allow"
      Principal = { AWS = local.account_root }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

resource "aws_kms_alias" "statements" {
  name          = "alias/ledgerline-statements-${var.environment}"
  target_key_id = aws_kms_key.statements.key_id
}

# Customer statements (disaster-recovery bucket)
resource "aws_kms_key" "statements_dr" {
  provider = aws.dr

  description             = "Encrypts the disaster-recovery copy of customer statements"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AccountAdministration"
      Effect    = "Allow"
      Principal = { AWS = local.account_root }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

resource "aws_kms_alias" "statements_dr" {
  provider = aws.dr

  name          = "alias/ledgerline-statements-dr-${var.environment}"
  target_key_id = aws_kms_key.statements_dr.key_id
}

# Container images and service logs
resource "aws_kms_key" "operations" {
  description             = "Encrypts ledgerline images, volumes, logs and alerts"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = local.account_root }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "CloudWatchLogs"
        Effect    = "Allow"
        Principal = { Service = "logs.${var.region}.amazonaws.com" }
        Action    = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
        Resource  = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/rds/instance/ledgerline-db-${var.environment}/*"
          }
        }
      },
      {
        Sid       = "CloudWatchAlarmsToSns"
        Effect    = "Allow"
        Principal = { Service = "cloudwatch.amazonaws.com" }
        Action    = ["kms:Decrypt", "kms:GenerateDataKey*"]
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "operations" {
  name          = "alias/ledgerline-operations-${var.environment}"
  target_key_id = aws_kms_key.operations.key_id
}

# Payment event queues; the payments gateway encrypts, ledgerline-worker decrypts
resource "aws_kms_key" "payments" {
  description             = "Encrypts Ledgerline payment queues"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = local.account_root }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "PaymentsGatewayPublish"
        Effect    = "Allow"
        Principal = { AWS = var.payments_gateway_role_arn }
        Action    = ["kms:GenerateDataKey", "kms:Decrypt"]
        Resource  = "*"
        Condition = {
          StringEquals = { "kms:ViaService" = "sqs.${var.region}.amazonaws.com" }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "payments" {
  name          = "alias/ledgerline-payments-${var.environment}"
  target_key_id = aws_kms_key.payments.key_id
}
