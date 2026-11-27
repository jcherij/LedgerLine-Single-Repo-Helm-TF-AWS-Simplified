# Payment events from the payments gateway, consumed by ledgerline-worker

resource "aws_sqs_queue" "payments_dlq" {
  name                              = "ledgerline-payments-dlq-${var.environment}"
  message_retention_seconds         = 1209600
  kms_master_key_id                 = aws_kms_key.payments.arn
  kms_data_key_reuse_period_seconds = 300
}

resource "aws_sqs_queue" "payments" {
  name                              = "ledgerline-payments-${var.environment}"
  visibility_timeout_seconds        = 120
  message_retention_seconds         = 345600
  receive_wait_time_seconds         = 20
  kms_master_key_id                 = aws_kms_key.payments.arn
  kms_data_key_reuse_period_seconds = 300

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.payments_dlq.arn
    maxReceiveCount     = 5
  })
}

# Only the payments queue may send to the dead-letter queue
resource "aws_sqs_queue_redrive_allow_policy" "payments_dlq" {
  queue_url = aws_sqs_queue.payments_dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.payments.arn]
  })
}

locals {
  deny_insecure_transport = {
    Sid       = "DenyInsecureTransport"
    Effect    = "Deny"
    Principal = "*"
    Action    = "sqs:*"
    Condition = { Bool = { "aws:SecureTransport" = "false" } }
  }
}

# Payments queue: the payments gateway may send; TLS only
resource "aws_sqs_queue_policy" "payments" {
  queue_url = aws_sqs_queue.payments.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      merge(local.deny_insecure_transport, { Resource = aws_sqs_queue.payments.arn }),
      {
        Sid       = "PaymentsGatewaySend"
        Effect    = "Allow"
        Principal = { AWS = var.payments_gateway_role_arn }
        Action    = "sqs:SendMessage"
        Resource  = aws_sqs_queue.payments.arn
      }
    ]
  })
}

# Dead-letter queue: TLS only
resource "aws_sqs_queue_policy" "payments_dlq" {
  queue_url = aws_sqs_queue.payments_dlq.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [merge(local.deny_insecure_transport, { Resource = aws_sqs_queue.payments_dlq.arn })]
  })
}

# Alerts for the payments operations team
resource "aws_sns_topic" "alerts" {
  name              = "ledgerline-alerts-${var.environment}"
  kms_master_key_id = aws_kms_key.operations.arn
}

resource "aws_sns_topic_subscription" "alerts_email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Alert when payments fail settlement repeatedly and land in the dead-letter queue
resource "aws_cloudwatch_metric_alarm" "payments_dlq" {
  alarm_name          = "ledgerline-payments-dlq-${var.environment}"
  alarm_description   = "Payments in the Ledgerline dead-letter queue"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = aws_sqs_queue.payments_dlq.name }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}
