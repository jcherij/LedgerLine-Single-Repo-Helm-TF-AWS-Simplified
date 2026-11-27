# ---------------------------------------------------------------
# Customer statements (primary)
# ---------------------------------------------------------------

resource "aws_s3_bucket" "statements" {
  bucket              = "northbridge-ledgerline-statements-${var.environment}"
  object_lock_enabled = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "statements" {
  bucket = aws_s3_bucket.statements.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.statements.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "statements" {
  bucket = aws_s3_bucket.statements.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Statements are retained for seven years
resource "aws_s3_bucket_object_lock_configuration" "statements" {
  bucket = aws_s3_bucket.statements.id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 2555
    }
  }

  depends_on = [aws_s3_bucket_versioning.statements]
}

resource "aws_s3_bucket_lifecycle_configuration" "statements" {
  bucket = aws_s3_bucket.statements.id

  rule {
    id     = "archive-and-clean-up"
    status = "Enabled"

    filter {}

    transition {
      days          = 365
      storage_class = "GLACIER_IR"
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER_IR"
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.statements]
}

resource "aws_s3_bucket_public_access_block" "statements" {
  bucket = aws_s3_bucket.statements.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "statements" {
  bucket        = aws_s3_bucket.statements.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "statements/"
}

# ---------------------------------------------------------------
# Disaster-recovery copy, written nightly by ledgerline-worker
# ---------------------------------------------------------------

resource "aws_s3_bucket" "statements_dr" {
  provider = aws.dr
  bucket   = "northbridge-ledgerline-statements-dr-${var.environment}"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "statements_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.statements_dr.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.statements_dr.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "statements_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.statements_dr.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "statements_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.statements_dr.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ---------------------------------------------------------------
# Server access logs for the statements bucket
# (S3 access logging delivers only to buckets using SSE-S3)
# ---------------------------------------------------------------

resource "aws_s3_bucket" "access_logs" {
  bucket = "northbridge-ledgerline-access-logs-${var.environment}"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    id     = "expire-logs"
    status = "Enabled"

    filter {}

    expiration {
      days = 400
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.access_logs]
}

# ---------------------------------------------------------------
# Bucket policies: TLS only; access logs written by the S3 logging service
# ---------------------------------------------------------------

data "aws_iam_policy_document" "tls_only" {
  for_each = {
    primary = aws_s3_bucket.statements.arn
    dr      = aws_s3_bucket.statements_dr.arn
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [each.value, "${each.value}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

data "aws_iam_policy_document" "access_logs" {
  source_policy_documents = [
    replace(data.aws_iam_policy_document.tls_only["primary"].json, aws_s3_bucket.statements.arn, aws_s3_bucket.access_logs.arn)
  ]

  statement {
    sid       = "S3ServerAccessLogs"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.access_logs.arn}/statements/*"]

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.statements.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "statements" {
  bucket     = aws_s3_bucket.statements.id
  policy     = data.aws_iam_policy_document.tls_only["primary"].json
  depends_on = [aws_s3_bucket_public_access_block.statements]
}

resource "aws_s3_bucket_policy" "statements_dr" {
  provider   = aws.dr
  bucket     = aws_s3_bucket.statements_dr.id
  policy     = data.aws_iam_policy_document.tls_only["dr"].json
  depends_on = [aws_s3_bucket_public_access_block.statements_dr]
}

resource "aws_s3_bucket_policy" "access_logs" {
  bucket     = aws_s3_bucket.access_logs.id
  policy     = data.aws_iam_policy_document.access_logs.json
  depends_on = [aws_s3_bucket_public_access_block.access_logs]
}
