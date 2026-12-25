#!/usr/bin/env bash
# Reset the demo between dry runs (guide Phase 8, step 1).
#
# What it does:
#   1. Lists open PRs on infra-live whose branch starts with "request/".
#      Dry run (default): prints the close/delete commands.
#      --apply: closes those PRs and deletes their branches.
#      Branches listed in KEEP_BRANCHES are skipped in both modes.
#   2. Lists request folders added to main today (requests/test/ is skipped).
#   3. Prints the "destroy" workflow command for each folder. It never runs them;
#      a human runs them one by one.
#
# Usage: scripts/reset-demo.sh [--apply]
# Env:   GH_REPO (default sandisk-backstage-demo/infra-live)
#        KEEP_BRANCHES (space-separated, default "request/ec2-guardrail-demo request/eks-team-eks-xl";
#        set it to "" to close every request/* PR)
# Needs: gh (signed in), git, run from inside an infra-live checkout.
set -euo pipefail

REPO="${GH_REPO:-sandisk-backstage-demo/infra-live}"
# Space-separated branches never closed (the runbook keeps the tag guardrail PR and the
# EKS budget guardrail PR open).
KEEP_BRANCHES="${KEEP_BRANCHES-request/ec2-guardrail-demo request/eks-team-eks-xl}"
APPLY=false

case "${1:-}" in
  --apply) APPLY=true ;;
  "") ;;
  *)
    echo "Usage: $0 [--apply]" >&2
    exit 2
    ;;
esac

for tool in gh git; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "Missing tool: $tool" >&2
    exit 1
  }
done

echo "== 1. Open request/* pull requests on $REPO"
prs=$(gh pr list --repo "$REPO" --state open --limit 200 \
  --json number,headRefName \
  --jq '.[] | select(.headRefName | startswith("request/")) | "\(.number) \(.headRefName)"')

if [ -z "$prs" ]; then
  echo "None."
else
  while read -r number branch; do
    case " $KEEP_BRANCHES " in
      *" $branch "*)
        echo "Keeping PR #$number ($branch is in KEEP_BRANCHES)"
        continue
        ;;
    esac
    if [ "$APPLY" = true ]; then
      echo "Closing PR #$number and deleting branch $branch"
      gh pr close "$number" --repo "$REPO" --delete-branch \
        --comment "Closed by reset-demo.sh"
    else
      echo "gh pr close $number --repo $REPO --delete-branch --comment 'Closed by reset-demo.sh'"
    fi
  done <<<"$prs"
  if [ "$APPLY" = false ]; then
    echo "(dry run: re-run with --apply to close these PRs and delete their branches)"
  fi
fi

echo
echo "== 2. Request folders added to main today"
git fetch --quiet origin main
folders=$(git log origin/main --since=midnight --diff-filter=A --name-only --format= \
  -- 'requests/*/*/request.yaml' |
  grep -v '^requests/test/' |
  sed 's#/request.yaml$##' |
  sort -u || true)

if [ -z "$folders" ]; then
  echo "None."
  exit 0
fi
printf '%s\n' "$folders"

echo
echo "== 3. Destroy commands (not run; run each one yourself, then approve it in the 'approval' environment)"
while read -r dir; do
  [ -d "$dir" ] || echo "# note: $dir is not in this checkout; pull main first if the destroy fails"
  echo "gh workflow run destroy.yml --repo $REPO --ref main -f request_dir=$dir"
done <<<"$folders"
echo
echo "After the destroys finish, delete each folder from main in one PR per folder."
