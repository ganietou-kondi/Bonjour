---
name: ci-cd-team
description: Met en place une architecture CI/CD d'équipe sur n'importe quel dépôt GitHub - pipeline GitHub Actions qui détecte automatiquement la stack (Node.js, Python, Java/Spring Boot, PHP/Laravel, Go, .NET, Rust, Docker), branches personnelles feat/<nom> ou dev/<nom>, protection de main (push direct interdit, Pull Request + CI obligatoires) et livraison conditionnée à 10 Pull Requests fusionnées. À utiliser dès que l'utilisateur parle de CI/CD, GitHub Actions, pipeline, protection de branche, branch protection, workflow d'équipe, pull requests obligatoires, bloquer le push sur main ou règle des 10 PR, même sans citer ce skill.
---

# ci-cd-team

Installe sur le dépôt courant : un pipeline CI universel, la politique de branches d'équipe,
la protection de `main` et la règle de livraison « 10 Pull Requests ».

## Ce que ce skill produit

| Fichier installé dans le dépôt cible | Source (dans ce skill) | Rôle |
|---|---|---|
| `.github/workflows/ci.yml` | `templates/workflows/ci.yml` | Détecte la stack, build + tests. Job final **`CI Gate`** |
| `.github/workflows/branch-policy.yml` | `templates/workflows/branch-policy.yml` | Refuse les PR dont la branche n'est pas `feat/*` ou `dev/*`. Job **`Branch Name Policy`** |
| `.github/workflows/release-gate.yml` | `templates/workflows/release-gate.yml` | Compte les PR fusionnées ; release + déploiement si >= 10 |
| `.github/PULL_REQUEST_TEMPLATE.md` | `templates/PULL_REQUEST_TEMPLATE.md` | Checklist de PR |
| *(exécuté, non copié)* | `templates/setup-branch-protection.sh` | Pose les Branch Protection Rules via `gh api` |

## Procédure (suivre dans l'ordre)

### 1. Pré-vérifications
- `git rev-parse --is-inside-work-tree` et `git remote get-url origin` : le dépôt doit avoir un remote GitHub. Sinon, le dire et s'arrêter.
- `gh auth status` : la CLI GitHub doit être connectée avec droits **admin** sur le dépôt. Sinon, demander à l'utilisateur de lancer `gh auth login`.
- Branche protégée par défaut : `main`. Si le dépôt utilise `master`, adapter `--branch` et les `branches: [main]` des workflows.
- Plan GitHub : sur un dépôt **privé en plan Free**, la protection de branche n'est pas disponible. Prévenir l'utilisateur (dépôt public, ou plan Pro/Team).

### 2. Détecter la stack (information pour l'utilisateur)
Lister les fichiers marqueurs présents, jusqu'à 3 niveaux de profondeur :

| Marqueur | Stack | Commandes exécutées par le pipeline |
|---|---|---|
| `package.json` | Node.js | install (npm/yarn/pnpm selon lockfile), `lint`, `build`, `test` si présents |
| `pyproject.toml`, `requirements.txt`, `setup.py`, `Pipfile` | Python | pip install, `pytest` |
| `pom.xml` | Java Maven / Spring Boot | `mvn -B verify` (ou `./mvnw`) |
| `build.gradle(.kts)` | Java Gradle | `./gradlew build` |
| `composer.json` | PHP / Laravel | `composer install`, `php artisan test` ou phpunit |
| `go.mod` | Go | `go build ./...`, `go test ./...` |
| `*.sln`, `*.csproj` | .NET | restore, build, test |
| `Cargo.toml` | Rust | `cargo build`, `cargo test` |
| `Dockerfile` | Docker | `docker build` (sans push) |

Le workflow refait cette détection à chaque exécution : **ne pas la coder en dur**. Les monorepos
sont gérés (chaque stack est exécutée dans son propre dossier). Si une stack n'est pas dans la table,
ajouter un job dédié dans `ci.yml` en suivant le modèle existant, l'ajouter à `needs:` de `ci-gate`
et à la sortie du job `detect`.

### 3. Installer les fichiers
```bash
mkdir -p .github/workflows
cp <skill>/templates/workflows/*.yml .github/workflows/
cp <skill>/templates/PULL_REQUEST_TEMPLATE.md .github/
```
Ne jamais écraser un workflow existant sans demander : proposer une fusion ou un renommage.

### 4. Amorcer main AVANT de la protéger
Les fichiers doivent exister sur `main` pour que les checks `CI Gate` et `Branch Name Policy` soient connus de GitHub.
Faire ce **commit initial une seule fois**, avant la protection :
```bash
git add .github && git commit -m "ci: add ci-cd-team pipeline" && git push origin main
```
Si `main` est déjà protégée, passer par une branche `feat/ci-setup` et une PR.

### 5. Protéger main
Confirmer avec l'utilisateur (action qui modifie les réglages du dépôt), puis :
```bash
bash <skill>/templates/setup-branch-protection.sh --dry-run          # aperçu
bash <skill>/templates/setup-branch-protection.sh --reviews 1 --naming
```
- `--reviews N` : approbations requises (mettre `0` pour un dépôt à une seule personne ou pour la démo).
- `--naming` : ajoute en plus un ruleset qui interdit de créer des branches hors `feat/*` / `dev/*` (nécessite un plan qui supporte les rulesets ; sinon le workflow `Branch Policy` suffit).

Résultat : push direct sur `main` refusé (admins inclus), PR obligatoire, checks `CI Gate` + `Branch Name Policy` obligatoires et branche à jour, force-push et suppression interdits.

### 6. Branches d'équipe
Chaque membre travaille uniquement sur sa branche :
```bash
git switch -c feat/<prenom>        # ou dev/<prenom>
git push -u origin feat/<prenom>
gh pr create --base main
```
Nom en minuscules, sans espace : `^(feat|dev)/[a-z0-9][a-z0-9._-]*$` (modifiable via la variable de dépôt `BRANCH_REGEX`).

### 7. Règle des 10 Pull Requests
Interprétation implémentée : chaque PR est fusionnée normalement dans `main` après CI verte ; la **livraison**
(release GitHub + déploiement) ne se déclenche que lorsque **10 PR** ont été fusionnées dans `main`
depuis la dernière release. Le workflow `release-gate.yml` :
1. se lance à chaque push sur `main` (donc à chaque fusion de PR) ;
2. compte les PR fusionnées après la date de la dernière release (`gh pr list --state merged`) ;
3. affiche `n / 10` dans le résumé du run ;
4. si `n >= 10`, crée la release `release-AAAA.MM.JJ-<run>` puis exécute l'étape `Deploy` (environnement `production`). La release remet le compteur à 0.

Le seuil se change sans modifier le code : variable de dépôt `PR_THRESHOLD`.
Si l'énoncé de l'utilisateur veut dire autre chose (par ex. bloquer tout merge avant 10 PR ouvertes), le dire et adapter ce workflow.

### 8. Vérifier et rendre compte
1. `bash <skill>/scripts/demo.sh 10` sur un **dépôt de test uniquement** : prouve le blocage du push direct puis crée/fusionne 10 PR.
2. Vérifier dans l'onglet **Actions** : `CI` (jobs de la stack détectée), `Branch Policy`, `Release Gate` (compteur, puis release).
3. Résumer à l'utilisateur : fichiers ajoutés, stack(s) détectée(s), règles actives, seuil, et ce qui n'a pas pu être vérifié.

## Règles pour l'agent
- Jamais de `git push --force`, jamais de push direct sur `main` après l'étape 4.
- Ne pas lancer `demo.sh` ni `setup-branch-protection.sh` sans l'accord explicite de l'utilisateur.
- Si `gh` est absent ou non authentifié, ne rien simuler : fournir les commandes à exécuter à la main.
- Les noms de checks requis (`CI Gate`, `Branch Name Policy`) doivent rester identiques dans les workflows et dans le script.

## Compatibilité avec d'autres agents
Ce fichier est du Markdown standard : voir `README.md` pour l'installer dans Claude Code (`.claude/skills/`),
Cursor (`.cursor/rules/`) et GitHub Copilot (`.github/copilot-instructions.md`).
