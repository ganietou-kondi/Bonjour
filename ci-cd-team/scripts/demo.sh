#!/usr/bin/env bash
# ci-cd-team : démonstration automatique sur un dépôt de TEST (jamais sur un vrai projet !)
# 1) prouve que le push direct sur main est refusé
# 2) crée N PR (feat/demo-i), attend la CI, les fusionne -> déclenche la release à N=10
# Usage : ./demo.sh [N=10]   (protection posée avec --reviews 0 pour pouvoir s'auto-fusionner)
set -euo pipefail
N="${1:-10}"
git checkout -q main && git pull -q --ff-only

echo "== Test 1 : push direct sur main (doit être REFUSÉ)"
echo "direct push $(date -u)" > DIRECT_PUSH_TEST.txt
git add DIRECT_PUSH_TEST.txt && git commit -qm "test: direct push"
if git push origin main 2>/dev/null; then
  echo "ECHEC : le push direct a été accepté, la protection n'est pas active"; exit 1
else
  echo "OK : push direct bloqué"
fi
git reset -q --hard origin/main

echo "== Test 2 : $N Pull Requests"
mkdir -p demo
for i in $(seq 1 "$N"); do
  git checkout -q main && git pull -q --ff-only
  b="feat/demo-$i"
  git checkout -q -b "$b"
  echo "demo $i $(date -u)" > "demo/demo-$i.txt"
  git add demo && git commit -qm "feat: demo $i"
  git push -q -u origin "$b"
  gh pr create --base main --head "$b" --title "feat: demo $i" --body "PR de démonstration $i/$N"
  sleep 20                                   # laisse les workflows démarrer
  gh pr checks "$b" --watch --fail-fast      # attend la CI verte
  gh pr merge "$b" --squash --delete-branch
  echo "   PR $i/$N fusionnée"
done
echo "Terminé : voir l'onglet Actions (CI, Release Gate) et la page Releases."
