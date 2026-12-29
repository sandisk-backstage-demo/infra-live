terraform {
  required_version = ">= 1.11"
  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "eks/sandisk-demo-eks/dev.tfstate"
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
      business_unit     = "Corporate-IT"
      department_name   = "Platform-Engineering"
      department_number = "1002"
      application       = "platform-demo"
      environment       = "dev"
    }
  }
}

module "eks" {
  source             = "git::https://github.com/sandisk-backstage-demo/terraform-modules.git//modules/eks-cluster?ref=v0.2.2"
  name               = "sandisk-demo-eks"
  environment        = "dev"
  node_instance_type = "m6a.large"
  node_count         = "2"
  kubernetes_version = "1.37"

  # Platform constants (sample values; replace with the real ARNs and CIDRs from IMPLEMENTATION-LOG.md).
  admin_principal_arn = "arn:aws:iam::704019167181:role/sbd-eks-admin"
  backstage_role_arn  = "arn:aws:iam::704019167181:role/sbd-backstage-eks-read"
  public_access_cidrs = ["54.84.86.123/32", "1.38.232.45/32"] # portal NAT IP + presenter IP
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

variable "created_date" {
  description = "Date the request was created (YYYY-MM-DD). Set by the plan/apply/destroy workflows as TF_VAR_created_date."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.created_date))
    error_message = "created_date must be YYYY-MM-DD."
  }
}
