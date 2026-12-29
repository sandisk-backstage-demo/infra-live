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
  source             = "git::https://github.com/sandisk-backstage-demo/terraform-modules.git//modules/eks-cluster?ref=v0.2.6"
  name               = "sandisk-demo-eks"
  environment        = "dev"
  node_instance_type = "m6a.large"
  node_count         = "2"
  kubernetes_version = "1.37"

  # Platform constants (sample values; replace with the real ARNs and CIDRs from IMPLEMENTATION-LOG.md).
  admin_principal_arn = "arn:aws:iam::704019167181:role/sbd-eks-admin"
  backstage_role_arn  = "arn:aws:iam::704019167181:role/sbd-backstage-eks-read"
  # Demo exception: API endpoint reachable from anywhere (IAM credentials and an access entry are still required).
  public_access_cidrs     = ["0.0.0.0/0"]
  allow_api_from_anywhere = true

  # Read-only console access (nodes, workloads) for every IAM Identity Center role in the account.
  # Full SSO role ARNs, path included (EKS access entries require it).
  console_view_principal_arns = [
    "arn:aws:iam::704019167181:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_Infra_AdministratorsRole_aa32cbd1c8135e93",
    "arn:aws:iam::704019167181:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_Infra_Leads_Role_0514889fa537c5ac",
    "arn:aws:iam::704019167181:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_PlatformAdminAccess_6ddf99aa813a6619",
    "arn:aws:iam::704019167181:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_PowerUserAccess_Prama_8d8afa84976bea53",
    "arn:aws:iam::704019167181:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_ReadOnlyAccess-PMO_267bc2d9e785f0b0",
  ]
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
