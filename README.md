# MQL5 Toolkit — indicateurs, scripts et skills

Collection d'outils de recherche MetaTrader 5 : indicateurs SMC/ICT, détecteur de motifs harmoniques, scripts Python d'analyse et bibliothèque de skills agents.

Auteur : [mahandrytiavina2024-a11y](https://github.com/mahandrytiavina2024-a11y)

## Ce que contient ce dépôt

| Dossier | Contenu |
|---|---|
| `indicators/` | 7 sources MQL5 : `SMC_Zones_Pro` et ses variantes (`V2`, `Context`, `Figures`, `Visual`), `HarmonicPlan`, `Attach_SMC_Zones_Pro`. |
| `scripts/` | 4 scripts Python : extraction des deals MT5, analyse de structure, backtest, balayage de paramètres. |
| `skills/` | 14 skills d'agents, 36 fichiers (`agent-guard`, `agent-reach`, `autopilot`, `code-review`, `trade`, `reverse-engineer-anything`, etc.). |
| `ea/` | `Gold_ATR_M15_NoGrid.mq5` — EA expérimental de recherche. |

## Points forts

- Indicateurs **lecture seule** : aucun ordre envoyé, affichage et export JSON uniquement.
- Détecteur harmonique : Gartley / Bat / Butterfly / Crab, zones PRZ et plan entrée/SL/TP.
- SMC/ICT : swings, BOS/CHoCH, Order Blocks, FVG, premium/discount, killzones.
- Scripts Python reproductifs branchés sur l'API `MetaTrader5` (lecture seule).
- Documentation dédiée : `docs/INDICATORS.md` et `docs/SKILLS.md`.

## Utilisation

```bash
pip install -r requirements.txt
python scripts/extract_bot_rules.py
python scripts/analyze_rules.py
python scripts/backtest_gold_atr_m15.py
python scripts/sweep_gold_atr.py
```

Pour les indicateurs : copier les `.mq5` de `indicators/` dans `MQL5\Indicators` puis compiler dans MetaEditor.

Pour les skills : copier les dossiers de `skills/claude/` dans `~/.claude/skills/` et ceux de `skills/agents/` dans `~/.agents/skills/`.

## Sécurité

Aucun secret, clé API, identifiant de compte ou nom de broker dans ce dépôt. Les chemins locaux sont remplacés par `%USERPROFILE%`. Seules des sources `.mq5` sont publiées — aucun binaire `.ex5`.
