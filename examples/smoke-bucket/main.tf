# Smoke test request for the GitOps pipeline (guide Phase 3, step 4).
# One private, encrypted S3 bucket named sbd-smoke-<ACCOUNT_ID>.
# Sample account 704019167181; replace it with the real demo account ID.

terraform {
  required_version = ">= 1.11"
  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "test/smoke-bucket/dev.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    # cloud, project, created_by and created_date are required on create by the
    # org SCP AwsMandatoryTagsForResources.
    tags = {
      cloud             = "aws"
      project           = "sandisk"
      created_by        = "amitvaja-prama"
      created_date      = var.created_date
      owner             = "amitvaja-prama"
      business_unit     = "Corporate-IT"
      department_name   = "Platform-Engineering"
      department_number = "1002"
      application       = "smoke-test"
      environment       = "dev"
    }
  }
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "smoke" {
  bucket = "sbd-smoke-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "smoke" {
  bucket = aws_s3_bucket.smoke.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "smoke" {
  bucket                  = aws_s3_bucket.smoke.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "smoke" {
  bucket = aws_s3_bucket.smoke.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

output "bucket_name" {
  value = aws_s3_bucket.smoke.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.smoke.arn
}

variable "created_date" {
  description = "Date the request was created (YYYY-MM-DD). Set by the plan/apply/destroy workflows as TF_VAR_created_date."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.created_date))
    error_message = "created_date must be YYYY-MM-DD."
  }
}
