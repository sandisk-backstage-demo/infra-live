#!/usr/bin/env bash
# Prints (never runs) the gh commands for the GitHub settings that the
# pipeline and the Backstage templates need (PENDING-WORK issues 3, 4 and 5):
#
#   3. Team access on infra-live: managers = write, payments = read
#      (the templates add the manager as a PR reviewer; GitHub rejects
#      reviewers without repo access with a 422).
#   4. GitHub Apps sbd-ci and Backstage installed on "All repositories"
#      (app repos such as payment-api are created later by a template).
#   5. Ruleset on request/* branches: only the Backstage App and the demo
#      accounts may create or push them.
#
# Review the output, then copy and run the commands yourself as an org owner.
#
# Usage: scripts/print-github-settings.sh
# Env (defaults are sample values; set the real ones):
#   GH_ORG               sandisk-backstage-demo
#   INFRA_REPO           infra-live
#   MANAGERS_TEAM        managers
#   PAYMENTS_TEAM        payments
#   MANAGER_LOGIN        amitvaja-prama
#   REQUESTER_LOGIN      amitvaja-prama
#   MANAGER_USER_ID      373006850   (numeric GitHub user ID)
#   REQUESTER_USER_ID    373006850
#   BACKSTAGE_APP_ID     123456     (numeric App ID of the Backstage GitHub App)
#   CI_APP_SLUG          sbd-ci
#   BACKSTAGE_APP_SLUG   sandisk-backstage
set -euo pipefail

GH_ORG="${GH_ORG:-sandisk-backstage-demo}"
INFRA_REPO="${INFRA_REPO:-infra-live}"
MANAGERS_TEAM="${MANAGERS_TEAM:-managers}"
PAYMENTS_TEAM="${PAYMENTS_TEAM:-payments}"
MANAGER_LOGIN="${MANAGER_LOGIN:-amitvaja-prama}"
REQUESTER_LOGIN="${REQUESTER_LOGIN:-amitvaja-prama}"
MANAGER_USER_ID="${MANAGER_USER_ID:-373006850}"
REQUESTER_USER_ID="${REQUESTER_USER_ID:-373006850}"
BACKSTAGE_APP_ID="${BACKSTAGE_APP_ID:-6356241}"
CI_APP_SLUG="${CI_APP_SLUG:-sbd-ci}"
BACKSTAGE_APP_SLUG="${BACKSTAGE_APP_SLUG:-sandisk-backstage-app}"

cat <<EOF
# ---------------------------------------------------------------------------
# Issue 3: org members, teams and team access on ${GH_ORG}/${INFRA_REPO}
# ---------------------------------------------------------------------------
gh api -X PUT "orgs/${GH_ORG}/memberships/${MANAGER_LOGIN}" -f role=member
gh api -X PUT "orgs/${GH_ORG}/memberships/${REQUESTER_LOGIN}" -f role=member
gh api -X PUT "orgs/${GH_ORG}/teams/${MANAGERS_TEAM}/memberships/${MANAGER_LOGIN}" -f role=member
gh api -X PUT "orgs/${GH_ORG}/teams/${PAYMENTS_TEAM}/memberships/${REQUESTER_LOGIN}" -f role=member
gh api -X PUT "orgs/${GH_ORG}/teams/${MANAGERS_TEAM}/repos/${GH_ORG}/${INFRA_REPO}" -f permission=push
gh api -X PUT "orgs/${GH_ORG}/teams/${PAYMENTS_TEAM}/repos/${GH_ORG}/${INFRA_REPO}" -f permission=pull
# Check:
gh api "repos/${GH_ORG}/${INFRA_REPO}/teams" --jq '.[] | "\(.slug) \(.permission)"'

# ---------------------------------------------------------------------------
# Issue 4: install ${CI_APP_SLUG} and ${BACKSTAGE_APP_SLUG} on "All repositories"
# ---------------------------------------------------------------------------
# GitHub has no API to switch an installation to "All repositories"; set it in
# the browser for each app (Configure -> Repository access -> All repositories):
#   https://github.com/organizations/${GH_ORG}/settings/installations
# Check (both lines must end with "all"):
gh api "orgs/${GH_ORG}/installations" --jq '.installations[] | select(.app_slug == "${CI_APP_SLUG}" or .app_slug == "${BACKSTAGE_APP_SLUG}") | "\(.app_slug) \(.repository_selection)"'

# ---------------------------------------------------------------------------
# Issue 5: ruleset on request/* (only the Backstage App and demo accounts may
# create or push these branches)
# ---------------------------------------------------------------------------
gh api -X POST "repos/${GH_ORG}/${INFRA_REPO}/rulesets" --input - <<'JSON'
{
  "name": "request-branches",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["refs/heads/request/*"], "exclude": [] } },
  "rules": [
    { "type": "creation" },
    { "type": "update", "parameters": { "update_allows_fetch_and_merge": false } }
  ],
  "bypass_actors": [
    { "actor_id": ${BACKSTAGE_APP_ID}, "actor_type": "Integration", "bypass_mode": "always" },
    { "actor_id": ${REQUESTER_USER_ID}, "actor_type": "User", "bypass_mode": "always" },
    { "actor_id": ${MANAGER_USER_ID}, "actor_type": "User", "bypass_mode": "always" }
  ]
}
JSON
# Check:
gh api "repos/${GH_ORG}/${INFRA_REPO}/rulesets" --jq '.[] | "\(.id) \(.name) \(.enforcement)"'
EOF
