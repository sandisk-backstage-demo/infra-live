# Smoke request: `sbd-smoke-<ACCOUNT_ID>`

A hand-written request that tests the `plan` → approval → `apply` → `destroy` pipeline without a golden path template.

This folder is a **template**. It lives in `examples/` so that pushing `infra-live` never starts `apply`: the workflows only watch `requests/**`. To run the smoke test, copy it to `requests/test/smoke-bucket/` on a branch and open a PR (see "How to use it"). Do not edit or plan it here.

## What it creates

One S3 bucket named `sbd-smoke-<ACCOUNT_ID>` in `us-east-1`:

- all public access blocked, object ownership `BucketOwnerEnforced` (ACLs off)
- default encryption SSE-S3 (`AES256`)
- the 6 required tags through provider `default_tags`

State: `s3://sbd-tfstate-<ACCOUNT_ID>/test/smoke-bucket/dev.tfstate` (S3 native locking). `catalog-info.yaml` points at `requests/test/smoke-bucket`, the path the copy has on `main` after the merge.

`.terraform.lock.hcl` pins `hashicorp/aws` with hashes for `linux_amd64` (CI runners) and `windows_amd64`. Copy it with the folder.

## Sample values

`main.tf` and `catalog-info.yaml` use the sample account `704019167181`. `request.yaml` uses the sample users `amitvaja-prama` and `amitvaja-prama`. Replace them with real values before you open the PR. The bucket name itself comes from `aws_caller_identity`, so it always matches the account the CI role runs in.

## How to use it

1. From an up-to-date `main` checkout of `infra-live`:

   ```bash
   git switch -c request/smoke-bucket
   mkdir -p requests/test
   cp -r examples/smoke-bucket requests/test/smoke-bucket
   git add requests/test/smoke-bucket
   git commit -m "test: smoke-bucket request"
   git push -u origin request/smoke-bucket
   gh pr create --base main --title "test: smoke-bucket" --body "Pipeline smoke test"
   ```

   The PR must add only this one folder. The `plan` check runs and posts the policy and cost comments.
2. A `managers` member approves the PR, then squash-merge it.
3. `apply` waits for the `approval` environment, then creates the bucket.
4. Remove it: Actions → `destroy` → Run workflow → `request_dir = requests/test/smoke-bucket`.

## Policy test (guide Phase 4 acceptance)

On a second branch, delete the `department_number` line from `default_tags` in `requests/test/smoke-bucket/main.tf` and open a PR. The `plan` check must turn red and the policy comment must list the missing tag. Close that PR without merging.

## Check locally

```bash
cd examples/smoke-bucket
terraform fmt -check
terraform init -backend=false
terraform validate
```
