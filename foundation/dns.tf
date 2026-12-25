# Off by default: the org SCP AwsMandatoryTagsForResources denies
# route53:CreateHostedZone unless tags are sent on create, and that API has no
# tag-on-create option, so it is denied for everyone in the Sandbox account.
# Set create_private_zone = true once the org admin allows it.
resource "aws_route53_zone" "private" {
  count = var.create_private_zone ? 1 : 0

  name    = var.private_zone_name
  comment = "Sandisk Backstage Demo private zone"

  vpc {
    vpc_id     = module.vpc.vpc_id
    vpc_region = var.region
  }
}
