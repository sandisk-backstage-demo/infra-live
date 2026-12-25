terraform {
  required_version = ">= 1.11"

  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "ec2/build-agent-01/dev.tfstate"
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
      business_unit     = "Storage"
      department_name   = "Platform-Engineering"
      department_number = "1002"
      application       = "build-agent"
      environment       = "dev"
    }
  }
}

module "ec2" {
  source        = "git::https://github.com/sandisk-backstage-demo/terraform-modules.git//modules/ec2-governed?ref=v0.2.0"
  name          = "build-agent-01"
  environment   = "dev"
  instance_type = "t3a.medium"
}

output "instance_id" {
  value = module.ec2.instance_id
}

output "private_ip" {
  value = module.ec2.private_ip
}

output "ssm_command" {
  value = module.ec2.ssm_command
}

variable "created_date" {
  description = "Date the request was created (YYYY-MM-DD). Set by the plan/apply/destroy workflows as TF_VAR_created_date."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.created_date))
    error_message = "created_date must be YYYY-MM-DD."
  }
}
