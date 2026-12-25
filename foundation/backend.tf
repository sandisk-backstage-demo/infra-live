# State lives in the bootstrap state bucket (sbd-tfstate-<ACCOUNT_ID>).
# Backend blocks cannot use variables. 704019167181 is a sample account ID:
# replace it with the real one before `terraform init`, or override it with
#   terraform init -backend-config="bucket=sbd-tfstate-<ACCOUNT_ID>"
terraform {
  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "foundation/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}
