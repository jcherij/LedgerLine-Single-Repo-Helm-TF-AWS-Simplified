# One IAM role per workload, assumed through the EKS service account (IRSA)

locals {
  workloads = {
    api    = "ledgerline-api"
    worker = "ledgerline-worker"
  }
  eks_oidc_issuer    = element(split("oidc-provider/", var.eks_oidc_provider_arn), 1)
  db_user_arn_prefix = "arn:aws:rds-db:${var.region}:${data.aws_caller_identity.current.account_id}:dbuser:${aws_db_instance.ledger.resource_id}"
}

data "aws_iam_policy_document" "assume" {
  for_each = local.workloads

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.eks_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.eks_oidc_issuer}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${each.value}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.eks_oidc_issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "workload" {
  for_each = local.workloads

  name               = "${each.value}-${var.environment}"
  assume_role_policy = data.aws_iam_policy_document.assume[each.key].json
}

# ledgerline-api: connect to the ledger as its own database user
data "aws_iam_policy_document" "api" {
  statement {
    actions   = ["rds-db:connect"]
    resources = ["${local.db_user_arn_prefix}/ledgerline_api"]
  }
}

# ledgerline-worker: ledger access, payment events from SQS, and statements in both buckets
data "aws_iam_policy_document" "worker" {
  statement {
    actions   = ["rds-db:connect"]
    resources = ["${local.db_user_arn_prefix}/ledgerline_worker"]
  }

  statement {
    actions = ["s3:GetObject", "s3:PutObject"]
    resources = [
      "${aws_s3_bucket.statements.arn}/statements/*",
      "${aws_s3_bucket.statements_dr.arn}/statements/*",
    ]
  }

  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.statements.arn, aws_s3_bucket.statements_dr.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["statements/*"]
    }
  }

  statement {
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [aws_kms_key.statements.arn, aws_kms_key.statements_dr.arn]
  }

  statement {
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:ChangeMessageVisibility",
      "sqs:GetQueueAttributes",
    ]
    resources = [aws_sqs_queue.payments.arn]
  }

  statement {
    actions   = ["kms:Decrypt"]
    resources = [aws_kms_key.payments.arn]
  }
}

resource "aws_iam_role_policy" "workload" {
  for_each = local.workloads

  name   = "${each.value}-access"
  role   = aws_iam_role.workload[each.key].id
  policy = each.key == "api" ? data.aws_iam_policy_document.api.json : data.aws_iam_policy_document.worker.json
}
