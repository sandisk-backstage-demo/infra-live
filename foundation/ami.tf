data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_ami_copy" "golden_al2023" {
  name              = "${var.name_prefix}-golden-al2023"
  description       = "Sandisk demo golden AMI (copy of Amazon Linux 2023 x86_64)"
  source_ami_id     = data.aws_ssm_parameter.al2023.insecure_value
  source_ami_region = var.region
  encrypted         = true

  tags = {
    Name   = "${var.name_prefix}-golden-al2023"
    golden = "true"
  }

  # Keep the copied AMI stable when AWS publishes a newer AL2023 image.
  # To refresh the golden AMI: terraform apply -replace=aws_ami_copy.golden_al2023
  lifecycle {
    ignore_changes = [source_ami_id]
  }
}
