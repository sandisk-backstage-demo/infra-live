output "state_bucket_name" {
  description = "Terraform state bucket (backend `bucket` for bootstrap, foundation and requests)."
  value       = aws_s3_bucket.state.bucket
}

output "audit_bucket_name" {
  description = "Audit bucket with Object Lock (GOVERNANCE). Use for vars.AUDIT_BUCKET in infra-live."
  value       = aws_s3_bucket.audit.bucket
}

output "github_oidc_provider_arn" {
  description = "IAM OIDC provider for GitHub Actions."
  value       = data.aws_iam_openid_connect_provider.github.arn
}

output "gha_plan_role_arn" {
  description = "Use for vars.GHA_PLAN_ROLE_ARN in infra-live."
  value       = aws_iam_role.plan.arn
}

output "gha_apply_role_arn" {
  description = "Use for vars.GHA_APPLY_ROLE_ARN in infra-live."
  value       = aws_iam_role.apply.arn
}

output "gha_app_deploy_role_arn" {
  description = "Use for vars.DEPLOY_ROLE_ARN in each app repository."
  value       = aws_iam_role.app_deploy.arn
}

output "gha_apply_trusted_sub" {
  description = "OIDC `sub` that sbd-gha-apply trusts (depends on github_plan_option)."
  value       = local.apply_sub
}
