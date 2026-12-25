# foundation

Shared AWS resources that every request relies on. Applied once from a laptop with an admin profile, after `../bootstrap`.

| File | What it creates |
|---|---|
| `network.tf` | VPC `sbd-vpc` (`terraform-aws-modules/vpc/aws` 6.9.0): `10.20.0.0/16`, 2 AZs, public `10.20.0.0/24`, `10.20.1.0/24`, private `10.20.10.0/24`, `10.20.11.0/24`, one NAT gateway, DNS hostnames and support on, ELB subnet tags |
| `dns.tf` | Private hosted zone `demo.sandisk.internal` attached to the VPC |
| `certificate.tf` | Demo CA (`Sandisk Demo Internal CA`) and wildcard cert `*.demo.sandisk.internal`, imported to ACM |
| `ami.tf` | Golden AMI `sbd-golden-al2023`, a copy of the latest Amazon Linux 2023 x86_64, tag `golden=true` |
| `ssm-helper.tf` | `sbd-ssm-helper` (`t3.micro`, private subnet, role `/sbd/sbd-ssm-helper` with `AmazonSSMManagedInstanceCore`, security group with no ingress) |
| `techdocs.tf` | TechDocs bucket `sbd-techdocs-<ACCOUNT_ID>` (private, SSE-S3, TLS only) |
| `cloudtrail.tf` | Multi-region trail `sbd-trail` and bucket `sbd-cloudtrail-<ACCOUNT_ID>`, only when `create_cloudtrail = true` |
| `ssm-parameters.tf` | The 7 SSM parameters of guide section 3.3 under `/sbd/` |
| `backstage-task-role-policy.json` | S3 read/write/list/delete on the TechDocs bucket only. The human attaches it to the portal's ECS task role |

## Security note: CA private key

The demo CA private key and the wildcard private key live only in **this foundation state** (in the `sbd-tfstate-<ACCOUNT_ID>` bucket, encrypted). They never appear in request states, because requests read only the ACM ARN from `/sbd/acm/wildcard_cert_arn`. That is acceptable for a demo. A real Sandisk CA would issue the certificate instead.

## Before the first apply

1. Replace the sample account ID `704019167181`:
   - in `backend.tf` (`bucket = "sbd-tfstate-<ACCOUNT_ID>"`; backend blocks cannot use variables), or pass `-backend-config="bucket=sbd-tfstate-<ACCOUNT_ID>"` to `terraform init`;
   - in `terraform.tfvars` (copy `terraform.tfvars.example`);
   - in `backstage-task-role-policy.json`.
2. Run `aws cloudtrail describe-trails`. If a trail already exists, set `create_cloudtrail = false`.
3. `terraform init`, `terraform plan`, review, then `terraform apply`.

The AWS provider refuses to run against any account other than `account_id` (`allowed_account_ids`).

## After apply

- Save the CA certificate for Phase 6: `terraform output -raw demo_ca_cert_pem > sbd-demo-ca.pem`, and trust it on the presenter laptop.
- Attach `backstage-task-role-policy.json` to the portal's ECS task role and add `TECHDOCS_BUCKET` (= `terraform output -raw techdocs_bucket_name`) to the Backstage secret.
- Check: `aws ssm get-parameters-by-path --path /sbd --recursive` lists 7 parameters.

## Golden AMI refresh

`aws_ami_copy` ignores changes to the source AMI, so a new AL2023 release does not show up as a plan diff. To refresh it on purpose:

```sh
terraform apply -replace=aws_ami_copy.golden_al2023
```

This also replaces `sbd-ssm-helper`.
