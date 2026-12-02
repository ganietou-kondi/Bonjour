# Guide d'utilisation des skills

Ce dépôt contient le skill **`ci-cd-team`**. Ce guide explique comment l'installer, le lancer avec un agent (OpenCode, Claude Code, Cursor, Copilot) et utiliser le pipeline qu'il met en place.

La méthode générale vaut pour n'importe quel skill OpenCode :

1. placer le dossier du skill dans `.opencode/skills/<nom>/` ;
2. ouvrir le projet dans l'agent ;
3. formuler une demande qui correspond à sa description ;
4. vérifier que l'agent suit bien les étapes du `SKILL.md` ;
5. valider les actions qui modifient le dépôt (protection, push, etc.).

---

## 1. À quoi sert `ci-cd-team`

Le skill installe sur un dépôt GitHub :

| Élément installé | Rôle |
|---|---|
| `.github/workflows/ci.yml` | Détecte la stack (Node, Python, Java, PHP, Go, .NET, Rust, Docker) et lance build + tests. Le job final **`CI Gate`** est le seul check requis. |
| `.github/workflows/branch-policy.yml` | Refuse les PR dont la branche source n'est pas `feat/*` ou `dev/*`. Check **`Branch Name Policy`**. |
| `.github/workflows/release-gate.yml` | Compte les PR fusionnées dans `main`. À 10 PR (par défaut), crée une release et lance le déploiement. |
| `.github/PULL_REQUEST_TEMPLATE.md` | Checklist de PR. |
| `setup-branch-protection.sh` | Configure la protection de `main` via `gh api`. |

Une fois installé, le fonctionnement est :

```text
main
  └── feat/<nom> ou dev/<nom>
        ├── commits
        ├── Pull Request vers main
        ├── CI Gate + Branch Name Policy
        └── merge
              └── Release Gate compte les PR
                    └── à 10 PR : release + Deploy
```

---

## 2. Prérequis

- Un dépôt **GitHub** avec un remote `origin`.
- **GitHub CLI** (`gh`) installée et authentifiée :
  ```bash
  gh auth status
  ```
  Le compte doit avoir les droits **admin** sur le dépôt.
- **`jq`** installé (utilisé par le script de protection) :
  ```bash
  jq --version
  ```
- Un dépôt **public**, ou un dépôt privé avec un plan GitHub payant. Sur un dépôt privé en plan Free, la protection de branche n'est pas disponible.
- La branche par défaut doit être **`main`**. Si le dépôt utilise `master`, adapte `--branch master` et les `branches: [main]` des workflows.

---

## 3. Installer le skill

### 3.1 Dans OpenCode (recommandé)

Place le dossier du skill à la racine du projet cible :

```bash
mkdir -p .opencode/skills
cp -r /home/ganietou/skills_ia/.opencode/skills/ci-cd-team .opencode/skills/
```

Vérifie :

```bash
ls .opencode/skills/ci-cd-team
head -5 .opencode/skills/ci-cd-team/SKILL.md
```

Tu dois voir `SKILL.md`, `README.md`, `scripts/` et `templates/`, avec un front-matter du type :

```yaml
---
name: ci-cd-team
description: ...
---
```

Redémarre OpenCode si tu as copié le skill pendant que la session était ouverte.

### 3.2 Dans Claude Code

```bash
cp -r ci-cd-team ~/.claude/skills/          # global
# ou
cp -r ci-cd-team <projet>/.claude/skills/   # projet
```

Puis demande : « Mets en place la CI/CD d'équipe sur ce dépôt. »

### 3.3 Dans Cursor

Copie le dossier dans le projet, puis crée `.cursor/rules/ci-cd-team.mdc` avec :

- `alwaysApply: false` ;
- la description du skill ;
- le contenu de `SKILL.md` sans le front-matter.

### 3.4 Dans GitHub Copilot

Copie le dossier dans le projet et ajoute dans `.github/copilot-instructions.md` :

```markdown
Pour la CI/CD, suis `ci-cd-team/SKILL.md`.
```

---

## 4. Utiliser le skill avec l'agent

### Étape 1 — Ouvrir le bon dépôt

Ouvre le dépôt cible dans OpenCode (pas le dépôt qui contient seulement le skill, sauf si c'est le même).

### Étape 2 — Formuler la demande

Tu peux utiliser une phrase naturelle, sans nommer le skill :

> « Mets en place la CI/CD d'équipe sur ce dépôt : pipeline GitHub Actions, branches `feat/<nom>` ou `dev/<nom>`, protection de `main` et livraison après 10 Pull Requests. »

Ou forcer explicitement :

> « Utilise le skill `ci-cd-team` et applique sa procédure pas à pas. »

### Étape 3 — Laisser l'agent faire les vérifications

L'agent doit normalement :

1. vérifier `git remote get-url origin` ;
2. vérifier `gh auth status` ;
3. détecter la stack du projet ;
4. regarder si des workflows existent déjà ;
5. proposer les fichiers à installer.

S'il te demande où se trouve le skill, indique :

```text
.opencode/skills/ci-cd-team
```

### Étape 4 — Valider l'installation des fichiers

L'agent copie :

```text
.github/workflows/ci.yml
.github/workflows/branch-policy.yml
.github/workflows/release-gate.yml
.github/PULL_REQUEST_TEMPLATE.md
```

Il doit ensuite **pousser ces fichiers sur `main` avant de protéger la branche**. C'est important : GitHub doit connaître les checks `CI Gate` et `Branch Name Policy` avant qu'ils deviennent obligatoires.

### Étape 5 — Valider la protection de `main`

L'agent doit **demander confirmation** avant de lancer :

```bash
bash .opencode/skills/ci-cd-team/templates/setup-branch-protection.sh --reviews 1 --naming
```

Choisis selon ton contexte :

| Contexte | `--reviews` | `--naming` | Remarque |
|---|---|---|---|
| Équipe | `1` | oui | Chaque PR doit être approuvée par un autre membre. |
| Solo / démo | `0` | non | Permet de fusionner seul. À remettre à `1` après le test. |

`--naming` ajoute un ruleset GitHub qui interdit les branches hors `feat/*` / `dev/*`. Selon le plan GitHub, les rulesets peuvent ne pas être disponibles ; le workflow `Branch Name Policy` reste la sécurité de base.

### Étape 6 — Vérifier

```bash
ls .github/workflows
git log --oneline -3
gh workflow list

REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)

gh api "repos/$REPO/branches/main/protection" \
  --jq '{checks: .required_status_checks.contexts,
         strict: .required_status_checks.strict,
         reviews: .required_pull_request_reviews.required_approving_review_count,
         admins: .enforce_admins.enabled,
         force_push: .allow_force_pushes.enabled,
         deletions: .allow_deletions.enabled}'
```

Résultat attendu :

- checks : `CI Gate` et `Branch Name Policy` ;
- `strict: true` : la branche doit être à jour avec `main` ;
- `admins: true` : même un admin ne peut pas pousser directement ;
- `force_push: false` et `deletions: false`.

---

## 5. Utiliser le pipeline au quotidien

### 5.1 Créer une branche personnelle

```bash
git switch main
git pull --ff-only
git switch -c feat/mon-prenom
```

Règles de nommage par défaut :

```text
^(feat|dev)/[a-z0-9][a-z0-9._-]*$
```

Exemples valides : `feat/marie`, `feat/fix-login`, `dev/paul`.
Exemples refusés : `marie`, `feature/login`, `Feat/Marie`.

### 5.2 Faire une modification et pousser

```bash
git add <fichiers>
git commit -m "feat: ma modification"
git push -u origin feat/mon-prenom
```

### 5.3 Ouvrir une Pull Request

```bash
gh pr create --base main --head feat/mon-prenom --fill
```

Ou depuis l'interface GitHub.

### 5.4 Attendre la CI

```bash
gh pr checks feat/mon-prenom --watch
```

Checks attendus :

- **`CI Gate`** : vert si la stack détectée compile et que les tests passent ;
- **`Branch Name Policy`** : vert si le nom de branche est conforme.

Si un check est rouge, la PR ne peut pas être fusionnée.

### 5.5 Faire approuver la PR

En mode équipe (`--reviews 1`), un autre membre doit approuver :

```bash
gh pr review <numéro> --approve
```

Un auteur ne peut pas approuver sa propre PR. Pour un test solo, utilise `--reviews 0`.

### 5.6 Fusionner

```bash
gh pr merge feat/mon-prenom --squash --delete-branch
```

La fusion déclenche `Release Gate` sur `main`.

### 5.7 Suivre le compteur de release

Ouvre **GitHub → Actions → Release Gate → dernier run → Summary**.

Tu y verras par exemple :

```text
PR fusionnées dans main depuis la dernière release : 3 / 10
Seuil atteint : false
```

À **10 PR**, le workflow :

1. crée une release `release-AAAA.MM.JJ-<run>` ;
2. exécute le job `Deploy` (environnement `production`) ;
3. remet le compteur à 0.

Vérifier les releases :

```bash
gh release list
```

> Le job `Deploy` est un point d'extension : remplace la commande d'exemple par ton vrai déploiement (SSH, cloud, registry, etc.).

---

## 6. Configurer le pipeline

Les réglages se font via des **variables de dépôt** GitHub (Settings → Secrets and variables → Actions → Variables), ou en CLI :

```bash
# Seuil de PR avant livraison (défaut : 10)
gh variable set PR_THRESHOLD --body 10

# Regex des noms de branches autorisés
gh variable set BRANCH_REGEX --body '^(feat|dev)/[a-z0-9][a-z0-9._-]*$'

# Versions des runtimes
gh variable set NODE_VERSION --body '20'
gh variable set PYTHON_VERSION --body '3.12'
gh variable set JAVA_VERSION --body '21'
gh variable set PHP_VERSION --body '8.3'
gh variable set DOTNET_VERSION --body '8.0.x'

gh variable list
```

Pour supprimer une variable :

```bash
gh variable delete PR_THRESHOLD
```

### Ajouter une approbation manuelle avant déploiement

GitHub → **Settings → Environments → New environment** → `production`, puis ajoute des **Required reviewers**. Le job `Deploy` attendra une validation avant de s'exécuter.

---

## 7. Utilisation manuelle (sans agent)

Si tu ne veux pas passer par l'agent :

```bash
# Depuis la racine du dépôt cible
mkdir -p .github/workflows

cp <chemin-du-skill>/templates/workflows/*.yml .github/workflows/
cp <chemin-du-skill>/templates/PULL_REQUEST_TEMPLATE.md .github/

git add .github
git commit -m "ci: add ci-cd-team pipeline"
git push origin main

bash <chemin-du-skill>/templates/setup-branch-protection.sh --reviews 1 --naming
```

Avec le skill de ce dépôt :

```bash
mkdir -p .github/workflows
cp .opencode/skills/ci-cd-team/templates/workflows/*.yml .github/workflows/
cp .opencode/skills/ci-cd-team/templates/PULL_REQUEST_TEMPLATE.md .github/

git add .github
git commit -m "ci: add ci-cd-team pipeline"
git push origin main

bash .opencode/skills/ci-cd-team/templates/setup-branch-protection.sh --reviews 1 --naming
```

> Si `main` est déjà protégée, ne pousse pas directement : passe par une branche `feat/ci-setup` et une PR.

---

## 8. Tester le skill sur un dépôt de test

Ne teste jamais `demo.sh` sur un vrai projet : il fusionne des PR et crée une release.

### 8.1 Créer un dépôt de test

```bash
cd /home/ganietou
mkdir -p skill-test-ci
cd skill-test-ci
git init -b main

cat > package.json <<'EOF'
{
  "name": "skill-test-ci",
  "version": "1.0.0",
  "scripts": { "test": "node --test" }
}
EOF

mkdir -p test
cat > test/demo.test.js <<'EOF'
const test = require('node:test');
const assert = require('node:assert');

test('addition', () => {
  assert.strictEqual(1 + 1, 2);
});
EOF

git add package.json test/demo.test.js
git commit -m "chore: projet Node minimal"

gh repo create skill-test-ci --public --source=. --remote=origin --push
```

### 8.2 Copier le skill

```bash
mkdir -p .opencode/skills
cp -r /home/ganietou/skills_ia/.opencode/skills/ci-cd-team .opencode/skills/
echo ".opencode/" >> .git/info/exclude
```

### 8.3 Lancer l'agent

Ouvre le dossier dans OpenCode et demande :

> « Mets en place la CI/CD d'équipe sur ce dépôt. »

Réponds `--reviews 0` pour pouvoir tester seul.

### 8.4 Vérifier l'installation

```bash
ls .github/workflows
gh workflow list

REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)
gh api "repos/$REPO/branches/main/protection" \
  --jq '{checks: .required_status_checks.contexts,
         reviews: .required_pull_request_reviews.required_approving_review_count}'
```

### 8.5 Tester les refus

**Mauvaise branche :**

```bash
git switch main && git pull --ff-only
git switch -c bad-branch
echo "test" > BAD.md
git add BAD.md
git commit -m "test: mauvaise branche"
git push -u origin bad-branch
gh pr create --base main --head bad-branch --title "test: bad branch" --body "test"
gh pr checks bad-branch --watch
```

Attendu : `Branch Name Policy` échoue, la PR est bloquée.

**Push direct :**

```bash
git switch main
echo "test" > DIRECT.md
git add DIRECT.md
git commit -m "test: push direct"
git push origin main
```

Attendu : rejet `GH006` / `protected branch hook declined`. Puis :

```bash
git reset --hard origin/main
```

**CI rouge :**

```bash
git switch -c feat/ci-rouge
sed -i 's/1 + 1, 2/1 + 1, 3/' test/demo.test.js
git add test/demo.test.js
git commit -m "test: CI rouge"
git push -u origin feat/ci-rouge
gh pr create --base main --head feat/ci-rouge --title "test: CI rouge" --body "test"
gh pr checks feat/ci-rouge --watch
```

Attendu : `Node.js` et `CI Gate` échouent, la PR est bloquée.

### 8.6 Tester la règle des 10 PR

```bash
git switch main && git pull --ff-only
bash .opencode/skills/ci-cd-team/scripts/demo.sh 10
```

Le script :

1. vérifie que le push direct sur `main` est refusé ;
2. crée 10 PR `feat/demo-1` à `feat/demo-10` ;
3. attend la CI et les fusionne ;
4. déclenche la release à la 10e PR.

Vérifie :

```bash
gh release list
```

> Si une PR a déjà été fusionnée avant la démo, lance `demo.sh 9` : 1 + 9 = 10.

### 8.7 Remettre la protection d'équipe

```bash
bash .opencode/skills/ci-cd-team/templates/setup-branch-protection.sh --reviews 1
```

---

## 9. Dépannage

### Le skill ne se déclenche pas

1. Vérifie que `.opencode/skills/ci-cd-team/SKILL.md` existe à la racine du projet.
2. Vérifie le front-matter (`name` et `description`).
3. Redémarre OpenCode après la copie.
4. Demande : « Quels skills sont disponibles ? »
5. Force l'utilisation : « Utilise le skill `ci-cd-team`. »

### La PR est bloquée alors que la CI est verte

- Il manque une approbation (`--reviews 1`).
- La branche n'est pas à jour avec `main` (`strict: true`) :
  ```bash
  gh pr update-branch <numéro>
  ```
- Une conversation n'est pas résolue (`required_conversation_resolution`).

### Le check `Branch Name Policy` n'apparaît pas

Le workflow doit être présent sur `main` **avant** la protection. Pousse-le via une branche et une PR, puis relance :

```bash
bash .opencode/skills/ci-cd-team/templates/setup-branch-protection.sh --reviews 1
```

### `git push origin main` est refusé

C'est normal : la protection est active. Travaille sur une branche `feat/*` ou `dev/*` et ouvre une PR.

### `gh` ou `jq` manque

```bash
gh auth login
# Debian/Ubuntu :
sudo apt install jq
```

### La protection de branche est indisponible

Un dépôt privé en plan Free ne permet pas la protection de branche. Passe le dépôt en public ou utilise un plan payant.

### `--naming` échoue

Les rulesets peuvent ne pas être disponibles sur ton plan. Le workflow `Branch Name Policy` continue de bloquer les mauvaises branches. Pense aussi à exclure les branches de bots (`dependabot/*`) si tu utilises le ruleset.

### La release ne se déclenche pas

- Vérifie `PR_THRESHOLD` :
  ```bash
  gh variable list
  ```
- Regarde le résumé du dernier run `Release Gate` : le compteur doit être `n / 10`.
- Vérifie que les PR sont bien **fusionnées**, pas seulement fermées.
- Si l'environnement `production` a des reviewers requis, approuve le déploiement dans Actions.

### La release ne déclenche pas un workflow `on: release`

C'est une limite de `GITHUB_TOKEN` : les workflows déclenchés par ce token ne relancent pas d'autres workflows. Utilise `workflow_dispatch` ou un token personnel si tu as besoin de ce comportement.

---

## 10. Bonnes pratiques

- **Jamais de `git push --force`** sur `main`.
- **Jamais `demo.sh` sur un vrai dépôt** : il fusionne des PR et crée une release.
- **Relis les changements de l'agent** avant de valider la protection de branche.
- **Ne commite pas de secrets** : utilise GitHub Secrets.
- En équipe : `--reviews 1`, branches `feat/<nom>` ou `dev/<nom>`, PR obligatoire.
- En solo/démo : `--reviews 0`, puis remets `--reviews 1` après le test.
- Le job `Deploy` est un exemple : remplace-le par ton vrai déploiement.
- Le seuil et la regex se changent sans modifier le code, via les variables GitHub.

---

## Aide-mémoire

| Action | Commande |
|---|---|
| Vérifier l'authentification | `gh auth status` |
| Voir les workflows | `gh workflow list` |
| Voir la protection de `main` | `gh api "repos/$REPO/branches/main/protection"` |
| Créer une branche | `git switch -c feat/<nom>` |
| Ouvrir une PR | `gh pr create --base main --fill` |
| Suivre la CI | `gh pr checks <branche> --watch` |
| Fusionner | `gh pr merge <branche> --squash --delete-branch` |
| Voir les releases | `gh release list` |
| Voir les runs | `gh run list` |
| Changer le seuil | `gh variable set PR_THRESHOLD --body 10` |
| Protéger `main` | `bash .opencode/skills/ci-cd-team/templates/setup-branch-protection.sh --reviews 1` |
| Tester sur un dépôt de test | `bash .opencode/skills/ci-cd-team/scripts/demo.sh 10` |
