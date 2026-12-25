resource "aws_s3_bucket" "techdocs" {
  bucket = "${var.name_prefix}-techdocs-${var.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "techdocs" {
  bucket = aws_s3_bucket.techdocs.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "techdocs" {
  bucket                  = aws_s3_bucket.techdocs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "techdocs" {
  bucket = aws_s3_bucket.techdocs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

data "aws_iam_policy_document" "techdocs_tls_only" {
  # The portal runs in another account; its task role also needs the matching
  # IAM policy in that account (backstage-task-role-policy.json).
  statement {
    sid       = "PortalList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.techdocs.arn]

    principals {
      type        = "AWS"
      identifiers = [var.portal_task_role_arn]
    }
  }

  statement {
    sid       = "PortalReadWrite"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.techdocs.arn}/*"]

    principals {
      type        = "AWS"
      identifiers = [var.portal_task_role_arn]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.techdocs.arn, "${aws_s3_bucket.techdocs.arn}/*"]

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

resource "aws_s3_bucket_policy" "techdocs" {
  bucket = aws_s3_bucket.techdocs.id
  policy = data.aws_iam_policy_document.techdocs_tls_only.json

  depends_on = [aws_s3_bucket_public_access_block.techdocs]
}
