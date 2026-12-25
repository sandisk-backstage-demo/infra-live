variable "account_id" {
  description = "AWS account ID of the demo sandbox. Sandbox account (AWS profile Sandbox)."
  type        = string
  default     = "704019167181"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit AWS account ID."
  }
}

variable "aws_region" {
  description = "The only allowed AWS region for the demo."
  type        = string
  default     = "us-east-1"
}

variable "github_org" {
  description = "GitHub organization that owns the demo repositories."
  type        = string
  default     = "sandisk-backstage-demo"
}

variable "infra_live_repo" {
  description = "Name of the GitOps repository that runs plan and apply."
  type        = string
  default     = "infra-live"
}

variable "github_plan_option" {
  description = "GitHub plan option from Phase 0. A or C: apply runs in the `approval` environment. B: apply runs on pushes to main."
  type        = string
  default     = "C" # GitHub Free plan: infra-live is public

  validation {
    condition     = contains(["A", "B", "C"], var.github_plan_option)
    error_message = "github_plan_option must be A, B or C."
  }
}

variable "approval_environment" {
  description = "GitHub environment that gates apply and destroy (options A and C)."
  type        = string
  default     = "approval"
}

variable "audit_retention_days" {
  description = "Default Object Lock retention (GOVERNANCE mode) for the audit bucket, in days."
  type        = number
  default     = 30
}

variable "github_org_id" {
  description = "Numeric ID of the GitHub org (gh api orgs/<org> --jq .id). Used by the immutable OIDC subject format."
  type        = string
  default     = "370868889"
}

variable "infra_live_repo_id" {
  description = "Numeric ID of the infra-live repo (gh api repos/<org>/infra-live --jq .id). Used by the immutable OIDC subject format."
  type        = string
  default     = "1511271311"
}
