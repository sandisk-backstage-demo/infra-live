terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75.0"
    }
  }
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.account_id]

  default_tags {
    # The org SCP AwsMandatoryTagsForResources denies creating buckets, VPCs,
    # clusters, databases, load balancers, secrets and hosted zones unless
    # these 7 tags are sent on the create call.
    tags = {
      cloud        = "aws"
      environment  = "dev"
      application  = "sbd-idp-demo"
      owner        = "amit.vaja"
      created_date = "2026-12-25"
      created_by   = "amit.vaja"
      project      = "sandisk"
      stack        = "bootstrap"
      managed_by   = "terraform"
    }
  }
}
