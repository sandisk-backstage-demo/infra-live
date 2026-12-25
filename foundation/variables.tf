variable "account_id" {
  description = "AWS account ID of the demo sandbox. 704019167181 is a sample value."
  type        = string
  default     = "704019167181"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "The only allowed AWS region for the demo."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix for every resource name."
  type        = string
  default     = "sbd"
}

variable "vpc_cidr" {
  description = "VPC CIDR (contract value 3.1)."
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnets" {
  description = "Public subnet CIDRs for az a and az b."
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.1.0/24"]
}

variable "private_subnets" {
  description = "Private subnet CIDRs for az a and az b."
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24"]
}

variable "private_zone_name" {
  description = "Private hosted zone attached to the VPC."
  type        = string
  default     = "demo.sandisk.internal"
}

variable "ssm_helper_instance_type" {
  description = "Instance type of the SSM port-forwarding helper."
  type        = string
  default     = "t3.micro"
}

variable "create_cloudtrail" {
  description = "Create a multi-region trail and its bucket. Set to false if `aws cloudtrail describe-trails` already lists a trail."
  type        = bool
  default     = false # Sandbox already has the multi-region trail teamIdcTrails
}

variable "default_tags" {
  description = "Tags applied to every foundation resource. cloud, environment, application, owner, created_date, created_by and project are required on create by the org SCP AwsMandatoryTagsForResources."
  type        = map(string)
  default = {
    cloud             = "aws"
    project           = "sandisk"
    created_by        = "amit.vaja"
    created_date      = "2026-12-25"
    owner             = "platform"
    business_unit     = "Corporate-IT"
    department_name   = "Platform-Engineering"
    department_number = "1002"
    application       = "sbd-foundation"
    environment       = "dev"
    managed_by        = "terraform"
  }
}

variable "portal_task_role_arn" {
  description = "ECS task role of the Backstage portal, which runs in the Finomics-Dev account. Gets TechDocs bucket access and may assume sbd-backstage-eks-read."
  type        = string
  default     = "arn:aws:iam::464994449524:role/sandisk-backstage-dev-task-role"
}

variable "create_private_zone" {
  description = "Create the Route 53 private hosted zone. Off because the org SCP blocks CreateHostedZone (no tag-on-create)."
  type        = bool
  default     = false
}
