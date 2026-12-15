# The S3 bucket that holds Terraform state for every folder in this repo.
#
# bucket_prefix lets AWS add a random suffix, so the name is unique worldwide
# without putting the account ID in the repo.
resource "aws_s3_bucket" "state" {
  #checkov:skip=CKV_AWS_18:Access logs for one state bucket in a personal account; CloudTrail covers API calls.
  #checkov:skip=CKV_AWS_144:Cross-region replication doubles cost; versioning covers mistakes, and the stack can be rebuilt.
  #checkov:skip=CKV2_AWS_62:Nothing needs to react to state writes.
  bucket_prefix = "slo-service-tfstate-"

  # A plan that would delete this bucket fails instead. Losing it loses the
  # record of everything Terraform manages.
  lifecycle {
    prevent_destroy = true
  }
}

# Every write keeps the previous version, so a broken state file can be rolled back.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Old versions are kept for 90 days, then deleted, so storage doesn't grow forever.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.state]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    # SSE-KMS with the AWS managed key for S3 (aws/s3): no key to pay for or
    # manage, and every decryption is recorded in CloudTrail. The bucket key cuts
    # the number of KMS requests (which are billed) to almost none.
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Refuse any request that doesn't use TLS.
data "aws_iam_policy_document" "state" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]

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

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.state.json

  depends_on = [aws_s3_bucket_public_access_block.state]
}
