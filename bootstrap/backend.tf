# State lives in the bucket this stack created. The first apply used local
# state and was migrated with `terraform init -migrate-state` (2026-12-25).
terraform {
  backend "s3" {
    bucket       = "sbd-tfstate-704019167181"
    key          = "bootstrap/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}
