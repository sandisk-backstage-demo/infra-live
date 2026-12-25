# The portal runs in a different account (Finomics-Dev) and reaches demo
# resources in this account through these grants:
#   - TechDocs bucket: read/write for the portal task role (bucket policy in techdocs.tf)
#   - sbd-backstage-eks-read: role the portal assumes to read the EKS cluster
# sbd-eks-admin is for people with admin access to this account who need kubectl.
#
# Both roles use path "/" on purpose: EKS access entries take the role ARN, and a
# path in the ARN is a common source of "Unauthorized" errors.

data "aws_iam_policy_document" "portal_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [var.portal_task_role_arn]
    }
  }
}

resource "aws_iam_role" "backstage_eks_read" {
  name               = "${var.name_prefix}-backstage-eks-read"
  description        = "Assumed by the portal task role (other account) to read EKS clusters. Permissions come from the EKS access entry only."
  assume_role_policy = data.aws_iam_policy_document.portal_assume.json
}

data "aws_iam_policy_document" "account_admins_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.account_id}:root"]
    }
  }
}

resource "aws_iam_role" "eks_admin" {
  name               = "${var.name_prefix}-eks-admin"
  description        = "Cluster-admin on demo EKS clusters (access entry). Assumable by principals in this account that are allowed sts:AssumeRole."
  assume_role_policy = data.aws_iam_policy_document.account_admins_assume.json
}
