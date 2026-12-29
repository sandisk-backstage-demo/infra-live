terraform {
  required_version = ">= 1.11"
  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "ecs-api/payment-api/dev.tfstate"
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
    # org SCP AwsMandatoryTagsForResources. created_date comes from the workflow
    # (date the request folder was first committed), so it never changes.
    tags = {
      cloud             = "aws"
      project           = "sandisk"
      created_by        = "amitvaja-prama"
      created_date      = var.created_date
      owner             = "amitvaja-prama"
      business_unit     = "Flash"
      department_name   = "Cloud-Infrastructure"
      department_number = "1001"
      application       = "payment-api"
      environment       = "dev"
    }
  }
}

module "app" {
  source            = "git::https://github.com/sandisk-backstage-demo/terraform-modules.git//modules/ecs-api-service?ref=v0.2.6"
  name              = "payment-api"
  environment       = "dev"
  size              = "small"
  db_instance_class = "db.t4g.micro"

  # Demo exception: public HTTPS on sandiskdemo.finomics.ai (ACM public certificate).
  internet_facing = true
  certificate_arn = "arn:aws:acm:us-east-1:704019167181:certificate/972898ff-f31f-4287-97c4-587e7aa566a5"
  public_hostname = "sandiskdemo.finomics.ai"
}

output "service_url" {
  value = module.app.service_url
}

output "ecr_repository_url" {
  value = module.app.ecr_repository_url
}

output "cluster_name" {
  value = module.app.cluster_name
}

output "service_name" {
  value = module.app.service_name
}

output "alb_dns_name" {
  value = module.app.alb_dns_name
}

output "db_endpoint" {
  value = module.app.db_endpoint
}

output "db_secret_arn" {
  value = module.app.db_secret_arn
}

variable "created_date" {
  description = "Date the request was created (YYYY-MM-DD). Set by the plan/apply/destroy workflows as TF_VAR_created_date."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.created_date))
    error_message = "created_date must be YYYY-MM-DD."
  }
}
