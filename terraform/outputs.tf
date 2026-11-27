output "ledger_endpoint" {
  description = "Ledger database endpoint (config.ledgerDbHost)"
  value       = aws_db_instance.ledger.address
}

output "statements_bucket" {
  description = "Primary statements bucket (config.statementsBucket)"
  value       = aws_s3_bucket.statements.bucket
}

output "statements_dr_bucket" {
  description = "Disaster-recovery statements bucket (config.statementsDrBucket)"
  value       = aws_s3_bucket.statements_dr.bucket
}

output "workload_role_arns" {
  description = "IAM roles for the service accounts (api.roleArn, worker.roleArn)"
  value       = { for k, r in aws_iam_role.workload : k => r.arn }
}

output "ingress_certificate_arn" {
  description = "Certificate for the load balancer (ingress.certificateArn)"
  value       = aws_acm_certificate.ingress.arn
}

output "image_repositories" {
  description = "ECR repositories"
  value       = { for k, r in aws_ecr_repository.images : k => r.repository_url }
}

output "operations_kms_key_arn" {
  description = "Key for the Redis volume storage class (storage.kmsKeyId)"
  value       = aws_kms_key.operations.arn
}

output "payments_queue_url" {
  description = "Payments queue consumed by ledgerline-worker (config.paymentsQueueUrl)"
  value       = aws_sqs_queue.payments.url
}

output "alerts_topic_arn" {
  description = "SNS topic for Ledgerline alerts; subscribe the on-call channel"
  value       = aws_sns_topic.alerts.arn
}
