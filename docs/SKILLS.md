# Skills — contenu, origine et exclusions

## Contenu

36 fichiers Markdown/Python répartis en 14 skills :

- `skills/claude/` : `agent-guard`, `agent-reach`, `autopilot`, `branche`, `cmd-art`, `code-review`, `code-security`, `investigue`, `livre`, `syncro-brain`, `trade`, `unit-tests`.
- `skills/agents/` : `agent-reach`, `reverse-engineer-anything`.

Les deux copies de `agent-reach` ne sont pas identiques : la version `claude` contient 10 fichiers de référence, la version `agents` en contient 4. Elles sont donc conservées séparément.

## Origine — point important

Le dossier `.claude/skills` local est un **clone** du dépôt tiers `https://github.com/agiprolabs/claude-trading-skills.git`. Ces skills ne sont donc pas intégralement des créations personnelles. Vérifie la licence auprès de l'auteur avant une redistribution publique.

## Exclus volontairement

| Élément | Raison |
|---|---|
| `.git/` imbriqué (avec son remote) | Métadonnées Git tierces, inutiles et potentiellement sensibles. |
| `trade/journal_decisions.md` | **Données personnelles de trading** : numéros de compte, tickets d'ordres, noms de broker, chemins locaux. |
| `__pycache__/`, `*.pyc` | Bytecode Python, exclu par `.gitignore`. |

## Assainissement appliqué

- Remplacement du chemin absolu du profil utilisateur par `%USERPROFILE%` dans tous les fichiers copiés.
- Audit après copie : 36 fichiers, **0 clé API, 0 token, 0 email, 0 numéro de compte, 0 chemin local**.
- Les 8 « constats » restants sont des constantes numériques (`2147483647`, `16777216`, `536870887`) et un exemple `127.0.0.1:3000` dans la documentation de `reverse-engineer-anything` — tous bénins.
