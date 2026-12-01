#!/usr/bin/env bash
# ci-cd-team : applique les Branch Protection Rules sur main via la CLI GitHub (gh).
# Usage : ./setup-branch-protection.sh [--repo owner/name] [--branch main]
#                                      [--reviews 1] [--naming] [--dry-run]
# Prérequis : gh authentifié (gh auth login) avec droits admin sur le dépôt.
set -euo pipefail

BRANCH="main"; REVIEWS=1; REPO=""; NAMING=false; DRY=false
REGEX='^(feat|dev)/[a-z0-9][a-z0-9._-]*$'
CHECKS='["CI Gate","Branch Name Policy"]'

while [ $# -gt 0 ]; do
  case "$1" in
    --repo)    REPO="$2"; shift 2 ;;
    --branch)  BRANCH="$2"; shift 2 ;;
    --reviews) REVIEWS="$2"; shift 2 ;;
    --naming)  NAMING=true; shift ;;
    --dry-run) DRY=true; shift ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "Option inconnue: $1" >&2; exit 2 ;;
  esac
done

command -v jq >/dev/null || { echo "jq est requis" >&2; exit 1; }
if ! $DRY; then
  command -v gh >/dev/null || { echo "gh (GitHub CLI) est requis" >&2; exit 1; }
  [ -n "$REPO" ] || REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)
fi

PROTECTION=$(jq -n --argjson checks "$CHECKS" --argjson n "$REVIEWS" '{
  required_status_checks: { strict: true, contexts: $checks },
  enforce_admins: true,
  required_pull_request_reviews: {
    dismiss_stale_reviews: true,
    required_approving_review_count: $n
  },
  restrictions: null,
  required_linear_history: false,
  allow_force_pushes: false,
  allow_deletions: false,
  required_conversation_resolution: true
}')

RULESET=$(jq -n --arg re "$REGEX" --arg b "refs/heads/$BRANCH" '{
  name: "team-branch-naming", target: "branch", enforcement: "active",
  conditions: { ref_name: { include: ["~ALL"], exclude: [$b] } },
  rules: [ { type: "branch_name_pattern",
             parameters: { name: "feat-or-dev", negate: false, operator: "regex", pattern: $re } } ]
}')

if $DRY; then
  echo "== Protection de $REPO:$BRANCH"; echo "$PROTECTION"
  $NAMING && { echo "== Ruleset de nommage"; echo "$RULESET"; }
  exit 0
fi

echo "-> Protection de la branche $BRANCH sur $REPO"
echo "$PROTECTION" | gh api -X PUT "repos/$REPO/branches/$BRANCH/protection" --input - >/dev/null

echo "-> Suppression automatique des branches fusionnées"
gh api -X PATCH "repos/$REPO" -F delete_branch_on_merge=true >/dev/null

if $NAMING; then
  echo "-> Ruleset de nommage des branches (feat/* ou dev/*)"
  echo "$RULESET" | gh api -X POST "repos/$REPO/rulesets" --input - >/dev/null \
    || echo "   (échec : rulesets indisponibles sur ce plan ; le workflow Branch Policy fait foi)"
fi

echo "-> Vérification"
gh api "repos/$REPO/branches/$BRANCH/protection" \
  --jq '{checks: .required_status_checks.contexts, strict: .required_status_checks.strict,
         enforce_admins: .enforce_admins.enabled,
         reviews: .required_pull_request_reviews.required_approving_review_count,
         force_push: .allow_force_pushes.enabled}'
echo "OK : push direct sur $BRANCH désormais refusé, PR + CI obligatoires."
