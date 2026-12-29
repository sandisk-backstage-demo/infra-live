# Contract values 3.3. Modules read these with data "aws_ssm_parameter" and
# the insecure_value attribute.

locals {
  ssm_parameters = {
    "/sbd/network/vpc_id" = {
      type  = "String"
      value = module.vpc.vpc_id
    }
    "/sbd/network/vpc_cidr" = {
      type  = "String"
      value = module.vpc.vpc_cidr_block
    }
    "/sbd/network/private_subnet_ids" = {
      type  = "StringList"
      value = join(",", module.vpc.private_subnets)
    }
    "/sbd/network/public_subnet_ids" = {
      type  = "StringList"
      value = join(",", module.vpc.public_subnets)
    }
    "/sbd/dns/zone_id" = {
      type  = "String"
      value = var.create_private_zone ? aws_route53_zone.private[0].zone_id : "none" # "none" = no private zone
    }
    "/sbd/dns/zone_name" = {
      type  = "String"
      value = var.private_zone_name
    }
    "/sbd/acm/wildcard_cert_arn" = {
      type  = "String"
      value = aws_acm_certificate.wildcard.arn
    }
    "/sbd/golden-ami/al2023" = {
      type  = "String"
      value = aws_ami_copy.golden_al2023.id
    }
  }
}

resource "aws_ssm_parameter" "foundation" {
  for_each = local.ssm_parameters

  name           = each.key
  type           = each.value.type
  insecure_value = each.value.value
}
