# ci-cd-team - Skill IA de CI/CD d'équipe

Skill universel (Claude Code, Cursor, GitHub Copilot) qui configure sur un dépôt GitHub :
pipeline CI multi-technologies, branches personnelles, protection de `main`, livraison après 10 Pull Requests.

## Contenu
```
ci-cd-team/
├── SKILL.md                         # instructions pour l'agent IA
├── README.md                        # ce fichier
├── scripts/demo.sh                  # démonstration (dépôt de test)
└── templates/
    ├── workflows/ci.yml             # CI + détection de stack + job "CI Gate"
    ├── workflows/branch-policy.yml  # nom de branche feat/* ou dev/*
    ├── workflows/release-gate.yml   # compteur de PR + release
    ├── PULL_REQUEST_TEMPLATE.md
    └── setup-branch-protection.sh   # Branch Protection Rules (gh api)
```

## Prérequis
- Un dépôt GitHub (public, ou privé avec plan Pro/Team pour la protection de branche)
- [GitHub CLI](https://cli.github.com) connectée : `gh auth login` (droits admin) et `jq`
- Git

## Installation du skill

| Agent | Installation |
|---|---|
| **Claude Code** | `cp -r ci-cd-team ~/.claude/skills/` (global) ou `<projet>/.claude/skills/ci-cd-team` (projet). Puis : « Mets en place la CI/CD d'équipe sur ce dépôt ». |
| **Cursor** | Copier le dossier dans le projet, puis créer `.cursor/rules/ci-cd-team.mdc` contenant le texte de `SKILL.md` (sans le front-matter) avec l'en-tête `alwaysApply: false` et la description du skill. |
| **GitHub Copilot** | Copier le dossier dans le projet et ajouter dans `.github/copilot-instructions.md` : « Pour la CI/CD, suis `ci-cd-team/SKILL.md` ». |

Dans tous les cas, l'agent lit `SKILL.md` et exécute la procédure ; vous pouvez aussi la dérouler à la main.

## Fonctionnement

1. **Détection de stack** : le job `detect` cherche les fichiers marqueurs (`package.json`, `pom.xml`, `composer.json`, `Dockerfile`...) jusqu'à 3 niveaux et ne lance que les jobs correspondants. Monorepos supportés.
2. **`CI Gate`** : job de synthèse (échoue si un job de stack échoue). C'est l'unique check requis, donc rien à reconfigurer quand la stack change.
3. **Branches** : `Branch Name Policy` refuse toute PR dont la source n'est pas `feat/<nom>` ou `dev/<nom>` ; `--naming` ajoute un ruleset GitHub.
4. **Protection de `main`** : PR obligatoire, checks obligatoires, branche à jour, applicable aux admins, force-push et suppression interdits. Un `git push origin main` est rejeté par GitHub.
5. **Règle des 10 PR** : `release-gate.yml` compte les PR fusionnées dans `main` depuis la dernière release ; à 10, il publie une release et déploie, puis le compteur repart à 0.

## Utilisation manuelle (sans agent)
```bash
cp templates/workflows/*.yml <projet>/.github/workflows/
cp templates/PULL_REQUEST_TEMPLATE.md <projet>/.github/
cd <projet> && git add .github && git commit -m "ci: add pipeline" && git push origin main
bash templates/setup-branch-protection.sh --reviews 1 --naming
```

## Configuration (Settings > Secrets and variables > Actions > Variables)
| Variable | Défaut | Effet |
|---|---|---|
| `PR_THRESHOLD` | `10` | Seuil de PR avant livraison |
| `BRANCH_REGEX` | `^(feat\|dev)/[a-z0-9][a-z0-9._-]*$` | Nom de branche autorisé |
| `NODE_VERSION`, `PYTHON_VERSION`, `JAVA_VERSION`, `PHP_VERSION`, `DOTNET_VERSION` | LTS / 3.12 / 21 / 8.3 / 8.0.x | Versions des runtimes |

Pour une approbation manuelle avant déploiement : Settings > Environments > `production` > Required reviewers.

## Démonstration sur un dépôt de test
1. Créer un dépôt de test avec un petit projet (ex. `package.json` + un test) et le cloner.
2. Installer le skill (étapes 3 et 4 de `SKILL.md`) puis `setup-branch-protection.sh --reviews 0` (0 pour pouvoir s'auto-fusionner).
3. Lancer `bash scripts/demo.sh 10` depuis le dépôt de test.
4. Preuves à capturer pour le rendu :
   - le terminal : `git push origin main` refusé (`protected branch hook declined`) ;
   - l'onglet **Actions** : runs `CI` (jobs de la stack), `Branch Policy`, `Release Gate` ;
   - une PR depuis `bad-branch` : check `Branch Name Policy` en échec ;
   - le résumé du run `Release Gate` (`n / 10`) puis la **release** créée à la 10e PR ;
   - Settings > Branches : la règle sur `main`.
5. Tester l'universalité : refaire avec un projet Python, Spring Boot ou Laravel et constater que d'autres jobs s'exécutent.

## Limites connues
- La protection de branche exige un dépôt public ou un plan GitHub payant (privé).
- Le ruleset de nommage (`--naming`) peut bloquer des branches de bots (ex. `dependabot/*`) : l'ajouter à l'exclusion ou ne pas l'utiliser.
- Les workflows déclenchés par le `GITHUB_TOKEN` n'en déclenchent pas d'autres : la release créée ne lance pas de workflow `on: release`.
- L'étape `Deploy` est un point d'extension : y placer la vraie commande de déploiement.
