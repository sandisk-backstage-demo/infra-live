# bootstrap

Shared AWS resources that every other stack depends on. Run once from a laptop with an admin profile.

| Resource | Name |
|---|---|
| Terraform state bucket (versioning, SSE-S3, public access blocked, TLS-only policy) | `sbd-tfstate-<ACCOUNT_ID>` |
| Audit bucket (Object Lock GOVERNANCE, 30 days default retention, versioning, SSE-S3, public access blocked, TLS-only policy) | `sbd-audit-<ACCOUNT_ID>` |
| GitHub OIDC provider | `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com` |
| CI role for plans | `sbd-gha-plan` |
| CI role for apply and destroy | `sbd-gha-apply` |
| CI role for app build and deploy | `sbd-gha-app-deploy` |

## Roles

All trust policies use `StringEquals` on `token.actions.githubusercontent.com:aud = sts.amazonaws.com` and `StringLike` on `sub`.

| Role | Trusted `sub` | Permissions |
|---|---|---|
| `sbd-gha-plan` | `repo:sandisk-backstage-demo/infra-live:pull_request` | `ReadOnlyAccess`; `s3:PutObject`, `s3:DeleteObject` on `sbd-tfstate-<ACCOUNT_ID>/*.tflock`; `s3:PutObject` on `sbd-audit-<ACCOUNT_ID>/plans/*` |
| `sbd-gha-apply` | option A/C: `repo:sandisk-backstage-demo/infra-live:environment:approval`; option B: `repo:sandisk-backstage-demo/infra-live:ref:refs/heads/main` | `PowerUserAccess`; IAM on `role/sbd/*`, `instance-profile/sbd/*`, `policy/sbd/*` (incl. `iam:PassRole`); `iam:CreateServiceLinkedRole` on `*`; `iam:GetRole` on its own role (read by the EKS module's `aws_iam_session_context`); OIDC provider actions only on `oidc-provider/oidc.eks.<REGION>.amazonaws.com/id/*` (EKS IRSA providers, not the GitHub provider) plus `iam:ListOpenIDConnectProviders` on `*`; state bucket read/write; `s3:PutObject` on `sbd-audit-<ACCOUNT_ID>/*` |
| `sbd-gha-app-deploy` | `repo:sandisk-backstage-demo/*:ref:refs/heads/main` | `ecr:GetAuthorizationToken` on `*`; ECR push/pull on `repository/*`; `ecs:UpdateService`, `ecs:DescribeServices` on `service/*` |

The CI roles live at IAM path `/`, outside `/sbd/`, so `sbd-gha-apply` cannot edit its own role or policies.

What the modules need from `sbd-gha-apply` (static review, PENDING-WORK issue 10):

- Everything outside IAM (EC2, ECS, ECR, ELB, RDS, Secrets Manager, EKS, KMS, CloudWatch Logs, Route 53, SSM, S3) comes from `PowerUserAccess`.
- IAM roles, instance profiles and policies are all created under `/sbd/` (`ec2-governed`, `ecs-api-service`, and the EKS cluster role, node role and cluster encryption policy via `iam_role_path`, `iam_role_path` on the node group and `encryption_policy_path`). `iam:PassRole` on `role/sbd/*` covers EKS `CreateCluster` / `CreateNodegroup`, ECS task definitions and EC2 instance profiles.
- Service-linked roles (EKS, EKS node groups, ECS, RDS, ELB, Auto Scaling) use `iam:CreateServiceLinkedRole`.
- Proven only on the first real apply: the EKS create path end to end, and service-linked-role creation in a fresh account.

If the IAM scoping blocks progress in the sandbox, a human may temporarily attach `AdministratorAccess` to `sbd-gha-apply`. That is demo-only and must be recorded in `IMPLEMENTATION-LOG.md`.

## GitHub plan option

`github_plan_option` (default `A`) selects the `sub` that `sbd-gha-apply` trusts:

- `A` or `C`: the apply and destroy jobs run in the GitHub environment `approval` (`approval_environment`).
- `B`: no environment; the apply job runs on pushes to `main`.

The `gha_apply_trusted_sub` output shows the value in use. It must match how `apply.yml` and `destroy.yml` run, otherwise `sts:AssumeRoleWithWebIdentity` fails.

## Usage

```sh
cp terraform.tfvars.example terraform.tfvars   # set the real account_id
terraform init
terraform plan -out=tfplan                     # human reviews
terraform apply tfplan                         # human approves
```

`allowed_account_ids` in the provider stops a run against any account other than `account_id`.

### Migrate state to S3

The first apply uses local state. Afterwards:

1. Uncomment the block in `backend.tf` and set `bucket` to the `state_bucket_name` output.
2. Run `terraform init -migrate-state` and answer `yes`.
3. Run `terraform plan`; it must show no changes. Delete the local `terraform.tfstate*` files.

## Outputs

| Output | Used for |
|---|---|
| `state_bucket_name` | backend `bucket` in foundation and every request |
| `audit_bucket_name` | `vars.AUDIT_BUCKET` in `infra-live` |
| `github_oidc_provider_arn` | reference |
| `gha_plan_role_arn` | `vars.GHA_PLAN_ROLE_ARN` in `infra-live` |
| `gha_apply_role_arn` | `vars.GHA_APPLY_ROLE_ARN` in `infra-live` |
| `gha_app_deploy_role_arn` | `vars.DEPLOY_ROLE_ARN` in each app repo |
| `gha_apply_trusted_sub` | check against the workflow setup |

## Notes

- The audit bucket uses GOVERNANCE mode on purpose. COMPLIANCE objects cannot be deleted by anyone, even root, until retention ends. Users with `s3:BypassGovernanceRetention` can still delete GOVERNANCE objects, which makes teardown possible.
- Object Lock can only be enabled when a bucket is created. Changing `object_lock_enabled` later replaces the bucket.
- Objects written to a bucket with default Object Lock retention need a `Content-MD5` or checksum header. The AWS CLI and SDKs send one by default.
