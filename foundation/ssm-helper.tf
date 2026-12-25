data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ssm_helper" {
  name               = "${var.name_prefix}-ssm-helper"
  path               = "/sbd/"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm_helper_core" {
  role       = aws_iam_role.ssm_helper.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_helper" {
  name = "${var.name_prefix}-ssm-helper"
  path = "/sbd/"
  role = aws_iam_role.ssm_helper.name
}

resource "aws_security_group" "ssm_helper" {
  name        = "${var.name_prefix}-ssm-helper"
  description = "SSM helper: no ingress, all egress (SSM agent and port forwarding)"
  vpc_id      = module.vpc.vpc_id

  tags = {
    Name = "${var.name_prefix}-ssm-helper"
  }
}

resource "aws_vpc_security_group_egress_rule" "ssm_helper_all" {
  security_group_id = aws_security_group.ssm_helper.id
  description       = "All outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_instance" "ssm_helper" {
  ami                    = aws_ami_copy.golden_al2023.id
  instance_type          = var.ssm_helper_instance_type
  subnet_id              = module.vpc.private_subnets[0]
  vpc_security_group_ids = [aws_security_group.ssm_helper.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_helper.name

  metadata_options {
    http_tokens   = "required"
    http_endpoint = "enabled"
  }

  root_block_device {
    encrypted = true
  }

  tags = {
    Name = "${var.name_prefix}-ssm-helper"
  }

  # The NAT gateway must exist before the SSM agent can reach SSM endpoints.
  depends_on = [module.vpc]
}
