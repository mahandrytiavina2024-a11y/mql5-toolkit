# Trading Research — GOLD-T / Dragon Phoenix

Dépôt de recherche reproductible autour d'un EA MetaTrader 5 (`DRAGON PHOENIX.ex5`) et d'un EA de substitution écrit pour l'étude.

## Avertissement

`Gold_ATR_M15_NoGrid` est **rejeté** par le backtest : drawdown maximal **212,2 %** du capital de départ et solde nul après **451 trades**. Ne pas l'utiliser en réel et ne pas l'attacher à un compte réel.

Toutes les mesures proviennent d'un compte **démo**. Aucun identifiant de compte, mot de passe, clé d'API ni chemin local n'est inclus dans ce dépôt.

## Résultats principaux

- 40 entrées observées le 2026-12-10, magics `76543` (SELL) et `76544` (BUY).
- Pas de grille **fixe en USD** : +4,044 USD (σ 0,361, n=8) puis ~8,0 USD (n=4), toujours contre la position.
- Deux stratégies dans le binaire : `DRAGON` (ouverture BUY + SELL au même prix) puis `MSEA` (grid).
- Sorties : magic 76543 **+54,87 USD** (n=13) ; magic 76544 **−19,18 USD** (n=19, σ 14,95, min −41,16).
- Déclencheur de la première entrée : **non identifié** (dispersion trop forte pour en déduire une règle).

Détails : `docs/FINDINGS.md` et `docs/facodu_extract_journal.md`.

## Contenu

| Dossier | Fichier | Rôle |
|---|---|---|
| `ea/` | `Gold_ATR_M15_NoGrid.mq5` | EA candidat (rejeté), source MQL5 |
| `indicators/` | sources `.mq5` | Indicateurs SMC et harmonique — voir `docs/INDICATORS.md` |
| `scripts/` | `extract_bot_rules.py` | Extraction des deals MT5 et alignement M1 |
| `scripts/` | `analyze_rules.py` | Mesure du pas de grille et des localisations |
| `scripts/` | `backtest_gold_atr_m15.py` | Backtest du candidat avec découpe temporelle |
| `scripts/` | `sweep_gold_atr.py` | Balayage de 15 configurations de risque |
| `docs/` | `facodu_extract_journal.md` | Journal daté des preuves |
| `docs/` | `FINDINGS.md` | Synthèse chiffrée et verdict |

## Reproduire

Windows + MetaTrader 5 connecté + Python avec le paquet `MetaTrader5`.

```bash
pip install -r requirements.txt
python scripts/extract_bot_rules.py
python scripts/analyze_rules.py
python scripts/backtest_gold_atr_m15.py
python scripts/sweep_gold_atr.py
```

L'extraction lit le terminal via l'API Python (lecture seule). `extract_bot_rules.py` écrit `bot_entries.json` dans le dossier courant ; `analyze_rules.py` le relit. Les dates, symboles et magics sont des constantes en tête de script.

## Limites du modèle

- Backtest Python des règles, **pas** le Strategy Tester MT5 avec ticks réels.
- Spread fixé à 0,49 USD ; commission et slippage absents.
- Si SL et TP sont touchés dans la même barre, le SL est privilégié (cas conservateur).
- 15 configurations testées : seuil de Bonferroni t ≈ 2,94 ; meilleur t observé = 2,20 → aucun edge démontré.

## Sécurité

Aucun secret dans ce dépôt. Les identifiants de compte, le nom du broker et les chemins locaux ont été remplacés par des placeholders (`<demo-account>`, `<broker>-Demo`, `<TERMINAL_ID>`, `%USERPROFILE%`). Le binaire `.ex5` d'origine n'est pas inclus.
