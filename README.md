# infra-live

GitOps repo for the Sandisk IDP demo. Every infrastructure request is one folder under `requests/<type>/<name>/`, written by a Backstage template (or by hand for `requests/test/`). Pull requests are planned and checked; merges are applied after manager approval.

## Layout

| Path | What |
|---|---|
| `bootstrap/` | State bucket, audit bucket, GitHub OIDC provider, CI roles (local state first, then migrated to S3) |
| `foundation/` | VPC, private DNS, demo CA and wildcard cert, golden AMI, SSM helper, TechDocs bucket, CloudTrail, SSM parameters |
| `requests/<type>/<name>/` | One request: `main.tf`, `request.yaml`, `README.md`, and `catalog-info.yaml` (not for `ecs-api`: its catalog entities live in the app repo). Not in the first push; the folder is created by the first request PR |
| `examples/smoke-bucket/` | Hand-written smoke request (one private, encrypted S3 bucket). A template: copy it to `requests/test/smoke-bucket/` on a branch to run the pipeline test |
| `.github/workflows/` | `plan.yml`, `apply.yml`, `destroy.yml` |
| `scripts/` | `preflight.sh` (readiness check), `reset-demo.sh` (clean up between dry runs), `print-github-settings.sh` (prints the gh commands for the GitHub settings below) |

## First push

The workflows only watch `requests/**`, and this repo ships with no `requests/` folder, so the first push to `main` starts no workflow. If an `apply` run starts anyway on the first commit, its `detect` job finds no parent commit (`HEAD~1`), prints a notice and stops; the `apply` job is skipped and never waits at the `approval` environment. The same happens when a merged PR only deletes a request folder.

## Flow

1. A PR changes **exactly one** request folder. The `plan` job runs `terraform plan`, the policy checks (from `terraform-modules` at `vars.POLICY_REF`, never from the PR), Infracost and the budget check, and comments on the PR.
2. A `managers` member approves the PR. Squash-merge only.
3. `apply` runs in two jobs. `detect` (no approval) finds the request folder changed by `HEAD~1..HEAD`. `apply` then waits for the `approval` environment, re-plans on `main`, re-checks policy, applies, and writes an audit record to `s3://<AUDIT_BUCKET>/applies/`. Its `policy_result` is `pass`, `fail`, or `not_run` when init, the re-plan, the policy checkout or the SSM lookup failed before the policy check ran.
4. `destroy` runs from Actions → `destroy` → Run workflow with `request_dir` (for example `requests/test/smoke-bucket`).

## Smoke test (pipeline proof)

After the GitHub settings and the bootstrap are done, run the smoke request as a PR. Never push it straight to `main`.

```bash
git switch -c request/smoke-bucket
mkdir -p requests/test
cp -r examples/smoke-bucket requests/test/smoke-bucket
git add requests/test/smoke-bucket
git commit -m "test: smoke-bucket request"
git push -u origin request/smoke-bucket
gh pr create --base main --title "test: smoke-bucket" --body "Pipeline smoke test"
```

Then approve, squash-merge, approve the `apply` run, and later destroy it with `request_dir=requests/test/smoke-bucket`. Details and the policy test are in `examples/smoke-bucket/README.md`.

## `request.yaml`

```yaml
type: ec2            # ec2 | ecs-api | eks (test: only requests/test/)
name: build-agent-01
environment: dev
requester: user:default/<login>
manager: <manager-github-login>
app_repo: ''         # only for ecs-api, e.g. payment-api
```

## GitHub settings

Set these before the first template run. `scripts/print-github-settings.sh` prints the matching `gh` commands with sample values (org `sandisk-backstage-demo`, requester and manager `amitvaja-prama` (one account, user ID `373006850`), Backstage App ID `6356241`); override them with environment variables. It never runs anything.

| Issue | Setting | Why |
|---|---|---|
| 3 | Add `amitvaja-prama` and `amitvaja-prama` (or the real accounts) to the org. Team `managers` has **write** on `infra-live`; team `payments` has at least **read**. | The templates add the manager as a PR reviewer. GitHub rejects a reviewer without repo access (422), and the scaffolder `publish:github:pull-request` step fails. |
| 4 | Install the CI App `sbd-ci` (Contents read, Actions read/write, Metadata read) and the Backstage GitHub App on **All repositories**. GitHub has no API for this; set it under org Settings → GitHub Apps → Configure → Repository access. | App repos such as `payment-api` are created later by a template. With "Only select repositories" the new repo is not covered: "Start app build" fails after a good apply, and the Backstage App cannot create repos. |
| 5 | Ruleset `request-branches` on `refs/heads/request/*`: rules "Restrict creations" and "Restrict updates", bypass list = the Backstage GitHub App (Integration), `amitvaja-prama`, `amitvaja-prama` (or the real accounts). | The Backstage App creates every `request/*` branch. If it is not on the bypass list, every template run fails at the PR step. The ruleset is also the mitigation in "Security notes". |

Other `infra-live` settings (from the implementation log): squash merge only; ruleset on `main` (require PR, 1 approval, required check `plan`, block force pushes); environment `approval` with required reviewers = team `managers` (option A/C); Actions variables `AWS_REGION`, `TF_VERSION` (`1.17.3`), `CONFTEST_VERSION` (`0.71.1`), `POLICY_REF`, `GHA_PLAN_ROLE_ARN`, `GHA_APPLY_ROLE_ARN`, `AUDIT_BUCKET`, `CI_APP_ID`; secrets `CI_APP_PRIVATE_KEY`, `INFRACOST_API_KEY`.

## Contract values

State bucket `sbd-tfstate-<ACCOUNT_ID>`, region `us-east-1`, Terraform `>= 1.11` with `use_lockfile = true`, AWS provider `hashicorp/aws` 6.x. Every request sets the 6 required tags (`owner`, `business_unit`, `department_name`, `department_number`, `application`, `environment`) with provider `default_tags`. Files here use the sample account `704019167181` until the real one is known. See section 3 of `Sandisk-IDP-Implementation-Guide.md`.

## Scripts

```bash
scripts/preflight.sh            # read-only; PASS/FAIL per check, exit 1 on any failure
SKIP_EKS=1 scripts/preflight.sh # before the EKS cluster exists
scripts/reset-demo.sh           # dry run: prints PR close and destroy commands
scripts/reset-demo.sh --apply   # closes request/* PRs and deletes their branches; destroy commands are still only printed
KEEP_BRANCHES="request/ec2-guardrail-demo request/other" scripts/reset-demo.sh --apply
                                # branches in KEEP_BRANCHES are never closed (default: request/ec2-guardrail-demo
                                # request/eks-team-eks-xl, the two guardrail PRs kept open for the demo)
scripts/print-github-settings.sh                       # prints the gh commands for issues 3, 4, 5 (sample values)
GH_ORG=my-org BACKSTAGE_APP_ID=987654 scripts/print-github-settings.sh
```

Deleting a request folder from `main` does not destroy its resources. Run `destroy` for the folder **before** merging the PR that deletes it; afterwards `main.tf` is gone from `main` and `destroy` fails.
That merge starts an `apply` run whose `detect` job sees the folder is gone; the `apply` job is skipped and no approval is needed.

## Security notes

Accepted demo risk: the `plan` job runs the PR branch's Terraform while it holds the `sbd-gha-plan` credentials (read-only, plus the state lock file and the audit `plans/` prefix) and the CI app token that reads `terraform-modules`. Anyone who can push a `request/*` branch could read both, for example with a `data "external"` source. Fork PRs get no secrets and no OIDC token.

For the demo, limit who can push `request/*` branches: give write access to `infra-live` only to the demo accounts and the Backstage GitHub App, and add the `request-branches` ruleset (issue 5 above) that restricts creating and updating `request/*` branches to them. A production setup would plan in a sandboxed runner or require an approval before `plan` runs.
