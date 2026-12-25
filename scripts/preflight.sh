#!/usr/bin/env bash
# Morning-of-demo readiness check (guide Phase 8, step 2). Read-only.
#
# Checks: AWS identity, SSM parameters, wildcard cert status, SSM helper online,
# EKS reachable, portal readiness returns 200, GitHub auth, infra-live variables
# and secrets present. Prints PASS/FAIL per check; exits 1 if any check fails.
#
# Usage: scripts/preflight.sh
# Env (defaults are the sample values; set the real ones):
#   EXPECTED_ACCOUNT_ID  704019167181
#   AWS_REGION           us-east-1
#   PORTAL_URL           https://sandisk-backstage.dev.finomix.ai
#   GH_REPO              sandisk-backstage-demo/infra-live
#   EKS_CLUSTER          sandisk-demo-eks
#   SKIP_EKS             set to 1 before Phase 7 is built
# Needs: aws, gh, curl, jq.
set -euo pipefail

EXPECTED_ACCOUNT_ID="${EXPECTED_ACCOUNT_ID:-704019167181}"
REGION="${AWS_REGION:-us-east-1}"
PORTAL_URL="${PORTAL_URL:-https://sandisk-backstage.dev.finomix.ai}"
REPO="${GH_REPO:-sandisk-backstage-demo/infra-live}"
EKS_CLUSTER="${EKS_CLUSTER:-sandisk-demo-eks}"
SKIP_EKS="${SKIP_EKS:-0}"

SSM_PARAMS=(
  /sbd/network/vpc_id
  /sbd/network/vpc_cidr
  /sbd/network/private_subnet_ids
  /sbd/dns/zone_id
  /sbd/dns/zone_name
  /sbd/acm/wildcard_cert_arn
  /sbd/golden-ami/al2023
)
REPO_VARS=(AWS_REGION TF_VERSION CONFTEST_VERSION POLICY_REF GHA_PLAN_ROLE_ARN GHA_APPLY_ROLE_ARN AUDIT_BUCKET)
# Optional: CI app (only needed if terraform-modules is private) and Infracost
# (cost comment and budget check). Missing ones are reported as WARN.
OPTIONAL_VARS=(CI_APP_ID)
OPTIONAL_SECRETS=(CI_APP_PRIVATE_KEY INFRACOST_API_KEY)

failures=0
pass() { printf 'PASS  %s\n' "$1"; }
warn() { printf 'WARN  %s\n' "$1"; }
fail() {
  printf 'FAIL  %s\n' "$1"
  failures=$((failures + 1))
}

missing_tools=()
for tool in aws gh curl jq; do
  command -v "$tool" >/dev/null 2>&1 || missing_tools+=("$tool")
done
if [ "${#missing_tools[@]}" -gt 0 ]; then
  echo "Missing tools: ${missing_tools[*]}" >&2
  exit 1
fi

# 1. AWS identity
if account=$(aws sts get-caller-identity --query Account --output text 2>/dev/null); then
  if [ "$account" = "$EXPECTED_ACCOUNT_ID" ]; then
    pass "AWS identity: account $account"
  else
    fail "AWS identity: account $account, expected $EXPECTED_ACCOUNT_ID"
  fi
else
  fail "AWS identity: aws sts get-caller-identity failed (sign in first)"
fi

# 2. SSM parameters
if invalid=$(aws ssm get-parameters --region "$REGION" --names "${SSM_PARAMS[@]}" \
  --query 'InvalidParameters' --output text 2>/dev/null); then
  if [ -z "$invalid" ] || [ "$invalid" = "None" ]; then
    pass "SSM parameters: all ${#SSM_PARAMS[@]} present"
  else
    fail "SSM parameters missing: $invalid"
  fi
else
  fail "SSM parameters: aws ssm get-parameters failed"
fi

# 3. Wildcard certificate
cert_arn=$(aws ssm get-parameter --region "$REGION" --name /sbd/acm/wildcard_cert_arn \
  --query Parameter.Value --output text 2>/dev/null || true)
if [ -n "$cert_arn" ]; then
  status=$(aws acm describe-certificate --region "$REGION" --certificate-arn "$cert_arn" \
    --query Certificate.Status --output text 2>/dev/null || echo "unknown")
  if [ "$status" = "ISSUED" ]; then
    pass "Wildcard certificate: ISSUED"
  else
    fail "Wildcard certificate: status $status"
  fi
else
  fail "Wildcard certificate: /sbd/acm/wildcard_cert_arn not readable"
fi

# 4. SSM helper online
helper_id=$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Name,Values=sbd-ssm-helper Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text 2>/dev/null || true)
if [ -n "$helper_id" ] && [ "$helper_id" != "None" ]; then
  ping=$(aws ssm describe-instance-information --region "$REGION" \
    --filters "Key=InstanceIds,Values=$helper_id" \
    --query 'InstanceInformationList[0].PingStatus' --output text 2>/dev/null || echo "unknown")
  if [ "$ping" = "Online" ]; then
    pass "SSM helper $helper_id: Online"
  else
    fail "SSM helper $helper_id: ping status $ping"
  fi
else
  fail "SSM helper: no running instance tagged Name=sbd-ssm-helper"
fi

# 5. EKS reachable
if [ "$SKIP_EKS" = "1" ]; then
  echo "SKIP  EKS (SKIP_EKS=1)"
else
  eks_status=$(aws eks describe-cluster --region "$REGION" --name "$EKS_CLUSTER" \
    --query cluster.status --output text 2>/dev/null || echo "missing")
  if [ "$eks_status" = "ACTIVE" ]; then
    endpoint=$(aws eks describe-cluster --region "$REGION" --name "$EKS_CLUSTER" \
      --query cluster.endpoint --output text)
    # Any HTTP status (even 401/403) proves the API endpoint answers from here.
    code=$(curl -sk -o /dev/null -m 10 -w '%{http_code}' "$endpoint/readyz" || true)
    if [ -n "$code" ] && [ "$code" != "000" ]; then
      pass "EKS $EKS_CLUSTER: ACTIVE, API answered HTTP $code"
    else
      fail "EKS $EKS_CLUSTER: ACTIVE but API endpoint not reachable from this network"
    fi
  else
    fail "EKS $EKS_CLUSTER: status $eks_status"
  fi
fi

# 6. Portal readiness
code=$(curl -s -o /dev/null -m 15 -w '%{http_code}' "$PORTAL_URL/.backstage/health/v1/readiness" || true)
if [ "$code" = "200" ]; then
  pass "Portal readiness: 200"
else
  fail "Portal readiness: HTTP ${code:-none} from $PORTAL_URL/.backstage/health/v1/readiness"
fi

# 7. GitHub auth
if gh auth status >/dev/null 2>&1; then
  pass "GitHub auth: signed in"
else
  fail "GitHub auth: run 'gh auth login'"
fi

# 8. infra-live variables and secrets (names only)
if vars=$(gh variable list --repo "$REPO" --json name --jq '.[].name' 2>/dev/null); then
  for v in "${REPO_VARS[@]}"; do
    if grep -qx "$v" <<<"$vars"; then pass "Repo variable $v"; else fail "Repo variable $v missing"; fi
  done
  for v in "${OPTIONAL_VARS[@]}"; do
    if grep -qx "$v" <<<"$vars"; then pass "Repo variable $v (optional)"; else warn "Repo variable $v not set (optional)"; fi
  done
else
  fail "Repo variables: cannot list variables on $REPO"
fi
if secrets=$(gh secret list --repo "$REPO" --json name --jq '.[].name' 2>/dev/null); then
  for s in "${OPTIONAL_SECRETS[@]}"; do
    if grep -qx "$s" <<<"$secrets"; then pass "Repo secret $s (optional)"; else warn "Repo secret $s not set (optional)"; fi
  done
else
  fail "Repo secrets: cannot list secrets on $REPO"
fi

echo
if [ "$failures" -eq 0 ]; then
  echo "All checks passed."
else
  echo "$failures check(s) failed."
  exit 1
fi
