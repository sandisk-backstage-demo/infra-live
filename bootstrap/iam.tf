locals {
  oidc_host = "token.actions.githubusercontent.com"
  repo_sub  = "repo:${var.github_org}/${var.infra_live_repo}"

  # GitHub "immutable subject" format: the sub claim carries the numeric org
  # and repo IDs, e.g. repo:<org>@<org_id>/<repo>@<repo_id>:pull_request.
  # infra-live uses it (use_immutable_subject = true), so the trust accepts both.
  repo_sub_immutable  = "repo:${var.github_org}@${var.github_org_id}/${var.infra_live_repo}@${var.infra_live_repo_id}"
  apply_sub_immutable = var.github_plan_option == "B" ? "${local.repo_sub_immutable}:ref:refs/heads/main" : "${local.repo_sub_immutable}:environment:${var.approval_environment}"

  # Options A and C gate apply with a GitHub environment; option B has none,
  # so apply runs on pushes to main. The `sub` claim differs accordingly.
  apply_sub = var.github_plan_option == "B" ? "${local.repo_sub}:ref:refs/heads/main" : "${local.repo_sub}:environment:${var.approval_environment}"

  # Paths for everything the modules create. The CI roles below use path "/"
  # so sbd-gha-apply cannot change its own role or policies.
  iam_sbd_resources = [
    "arn:aws:iam::${var.account_id}:role/sbd/*",
    "arn:aws:iam::${var.account_id}:instance-profile/sbd/*",
    "arn:aws:iam::${var.account_id}:policy/sbd/*",
  ]
}

# The GitHub OIDC provider already exists in the Sandbox account (created and
# owned by another team), and an account can hold only one provider per URL.
# Read it, never create, change or delete it.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://${local.oidc_host}"
}

data "aws_iam_policy_document" "trust" {
  for_each = {
    plan       = ["${local.repo_sub}:pull_request", "${local.repo_sub_immutable}:pull_request"]
    apply      = [local.apply_sub, local.apply_sub_immutable]
    app_deploy = ["repo:${var.github_org}/*:ref:refs/heads/main", "repo:${var.github_org}@${var.github_org_id}/*:ref:refs/heads/main"]
  }

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "${local.oidc_host}:sub"
      values   = each.value
    }
  }
}

# sbd-gha-plan: read-only, plus writing the state lock file and plan audit copies.

resource "aws_iam_role" "plan" {
  name                 = "sbd-gha-plan"
  description          = "GitHub Actions plan role for ${var.github_org}/${var.infra_live_repo} pull requests"
  assume_role_policy   = data.aws_iam_policy_document.trust["plan"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "plan_read_only" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "plan" {
  statement {
    sid       = "StateLockFile"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*.tflock"]
  }

  statement {
    sid       = "AuditPlans"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.audit.arn}/plans/*"]
  }
}

resource "aws_iam_role_policy" "plan" {
  name   = "sbd-gha-plan"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan.json
}

# sbd-gha-apply: PowerUserAccess plus IAM rights scoped to the /sbd/ path.

resource "aws_iam_role" "apply" {
  name                 = "sbd-gha-apply"
  description          = "GitHub Actions apply and destroy role for ${var.github_org}/${var.infra_live_repo}"
  assume_role_policy   = data.aws_iam_policy_document.trust["apply"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "apply_power_user" {
  role       = aws_iam_role.apply.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "apply" {
  statement {
    sid    = "IamOnSbdPath"
    effect = "Allow"
    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:UpdateRole",
      "iam:UpdateRoleDescription",
      "iam:UpdateAssumeRolePolicy",
      "iam:ListRoles",
      "iam:ListRoleTags",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:GetRolePolicy",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:CreateInstanceProfile",
      "iam:DeleteInstanceProfile",
      "iam:GetInstanceProfile",
      "iam:ListInstanceProfiles",
      "iam:ListInstanceProfilesForRole",
      "iam:ListInstanceProfileTags",
      "iam:TagInstanceProfile",
      "iam:UntagInstanceProfile",
      "iam:AddRoleToInstanceProfile",
      "iam:RemoveRoleFromInstanceProfile",
      "iam:CreatePolicy",
      "iam:DeletePolicy",
      "iam:GetPolicy",
      "iam:ListPolicies",
      "iam:ListPolicyTags",
      "iam:TagPolicy",
      "iam:UntagPolicy",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:ListEntitiesForPolicy",
      "iam:PassRole",
    ]
    resources = local.iam_sbd_resources
  }

  # EKS, ECS, RDS, ELB and Auto Scaling create their service-linked roles on first use.
  statement {
    sid       = "ServiceLinkedRoles"
    effect    = "Allow"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["*"]
  }

  # EKS CreateNodegroup checks that AWSServiceRoleForAmazonEKSNodegroup exists
  # with iam:GetRole on the caller's credentials. Read-only, service-linked roles only.
  statement {
    sid       = "ReadServiceLinkedRoles"
    effect    = "Allow"
    actions   = ["iam:GetRole"]
    resources = ["arn:aws:iam::${var.account_id}:role/aws-service-role/*"]
  }

  # The EKS module's aws_iam_session_context data source calls iam:GetRole on the
  # caller's own role (KMS key administrator and cluster-creator access entry).
  statement {
    sid       = "ReadOwnRole"
    effect    = "Allow"
    actions   = ["iam:GetRole"]
    resources = ["arn:aws:iam::${var.account_id}:role/sbd-gha-apply"]
  }

  # IRSA OIDC providers of EKS clusters only; the GitHub provider above stays out of reach.
  statement {
    sid    = "EksOidcProviders"
    effect = "Allow"
    actions = [
      "iam:CreateOpenIDConnectProvider",
      "iam:DeleteOpenIDConnectProvider",
      "iam:GetOpenIDConnectProvider",
      "iam:TagOpenIDConnectProvider",
      "iam:UntagOpenIDConnectProvider",
      "iam:ListOpenIDConnectProviderTags",
      "iam:UpdateOpenIDConnectProviderThumbprint",
      "iam:AddClientIDToOpenIDConnectProvider",
      "iam:RemoveClientIDFromOpenIDConnectProvider",
    ]
    resources = ["arn:aws:iam::${var.account_id}:oidc-provider/oidc.eks.${var.aws_region}.amazonaws.com/id/*"]
  }

  statement {
    sid       = "ListOidcProviders"
    effect    = "Allow"
    actions   = ["iam:ListOpenIDConnectProviders"]
    resources = ["*"]
  }

  statement {
    sid       = "StateBucketList"
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "StateBucketObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }

  statement {
    sid       = "AuditWrite"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.audit.arn}/*"]
  }
}

resource "aws_iam_role_policy" "apply" {
  name   = "sbd-gha-apply"
  role   = aws_iam_role.apply.id
  policy = data.aws_iam_policy_document.apply.json
}

# sbd-gha-app-deploy: push images to ECR and roll ECS services, from main of any org repo.

resource "aws_iam_role" "app_deploy" {
  name                 = "sbd-gha-app-deploy"
  description          = "GitHub Actions build and deploy role for ${var.github_org} app repositories"
  assume_role_policy   = data.aws_iam_policy_document.trust["app_deploy"].json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "app_deploy" {
  statement {
    sid       = "EcrLogin"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "EcrPushPull"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
    ]
    resources = ["arn:aws:ecr:${var.aws_region}:${var.account_id}:repository/*"]
  }

  statement {
    sid       = "EcsRollout"
    effect    = "Allow"
    actions   = ["ecs:UpdateService", "ecs:DescribeServices"]
    resources = ["arn:aws:ecs:${var.aws_region}:${var.account_id}:service/*"]
  }
}

resource "aws_iam_role_policy" "app_deploy" {
  name   = "sbd-gha-app-deploy"
  role   = aws_iam_role.app_deploy.id
  policy = data.aws_iam_policy_document.app_deploy.json
}
