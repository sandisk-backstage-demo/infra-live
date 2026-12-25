output "account_id" {
  description = "AWS account the foundation was applied to."
  value       = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "private_subnet_ids" {
  value = module.vpc.private_subnets
}

output "public_subnet_ids" {
  value = module.vpc.public_subnets
}

output "private_zone_id" {
  value = var.create_private_zone ? aws_route53_zone.private[0].zone_id : null
}

output "wildcard_cert_arn" {
  value = aws_acm_certificate.wildcard.arn
}

output "demo_ca_cert_pem" {
  description = "Demo CA certificate (public). Trust it on the presenter laptop."
  value       = tls_self_signed_cert.ca.cert_pem
}

output "golden_ami_id" {
  value = aws_ami_copy.golden_al2023.id
}

output "ssm_helper_instance_id" {
  value = aws_instance.ssm_helper.id
}

output "techdocs_bucket_name" {
  value = aws_s3_bucket.techdocs.id
}

output "cloudtrail_arn" {
  description = "ARN of the trail created here, or null when create_cloudtrail = false."
  value       = one(aws_cloudtrail.this[*].arn)
}

output "ssm_parameter_names" {
  value = sort(keys(aws_ssm_parameter.foundation))
}

output "backstage_eks_read_role_arn" {
  description = "Role the portal assumes for the Kubernetes plugin (kubernetes.io/aws-assume-role). Pass to the EKS template as backstage_role_arn."
  value       = aws_iam_role.backstage_eks_read.arn
}

output "eks_admin_role_arn" {
  description = "Cluster-admin role for kubectl. Pass to the EKS template as admin_principal_arn."
  value       = aws_iam_role.eks_admin.arn
}
