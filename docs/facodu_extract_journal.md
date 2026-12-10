# Journal — extraction du bot GOLD-T (magic 76543 / 76544)

Date : 2026-12-10. Compte : `<demo-account>` <broker>-Demo, MT5 build 6380.
Source : `MetaTrader5` interrogé en lecture seule dans la session + `mt5_mt5_*`.
Scripts : `%USERPROFILE%\AppData\Local\Temp\opencode\extract_bot_rules.py`,
`analyze_rules.py`, données brutes `bot_entries.json`.

## Étape 1 — extraction

- FAIT : 72 deals sur 2026-12-10, dont **40 entrées** et **32 sorties**, magics `76543` (SELL) et `76544` (BUY).
- FAIT : 40/40 entrées alignées sur barres M1 (même base de temps Python — aucun décalage UTC dans cette voie).
- FAIT : 4 positions ouvertes, **aucun SL/TP**, lots 0.01/0.02/0.03 SELL + 0.01 BUY, commentaires `MSEA|1|2|3`.
- FAIT : equity 87,38 USD pour balance 139,11 USD → floating −51,73 USD = **−37,2 %** de la balance.

## Étape 2 — pas de grille (règle de recovery)

| Transition | n | dP moyen | écart-type | min | max | dP/ATR14 moyen |
|---|---|---|---|---|---|---|
| MSEA\|1 → \|2 (SELL) | 5 | +4,044 USD | 0,361 | +3,52 | +4,45 | +0,844 |
| MSEA\|2 → \|3 (SELL) | 2 | +8,135 USD | 0,177 | +8,01 | +8,26 | +1,710 |
| MSEA\|1 → \|2 (BUY) | 3 | −4,183 USD | 0,093 | −4,26 | −4,08 | −0,694 |
| MSEA\|2 → \|3 (BUY) | 2 | −7,835 USD | 0,318 | −8,06 | −7,61 | −1,681 |

- FAIT : pas = **~4,00 USD (~400 points, point=0,01)** puis **~8,00 USD**, signe **contre la position** (SELL ajoute plus haut, BUY ajoute plus bas).
- FAIT : `dP/ATR14` très dispersé (0,58 → 2,21) alors que `dP` est serré (σ ≈ 0,36 sur n=8) → le pas est **fixe en USD**, pas ATR.
- FAIT : lots 0,01 → 0,02 → 0,03 (linéaire, pas de doubling exponentiel).

## Étape 3 — deux stratégies distinctes

- FAIT : commentaires `DRAGON\r|1` et `DRAGON\r|2` (19:41:38–19:41:57) puis `MSEA|n`.
- FAIT : `DRAGON` ouvre **BUY et SELL simultanément** au même prix (3775,44 / 3775,00) → hedge d'ouverture, n=5.
- FAIT : sorties magic 76543 : n=13, somme **+54,87 USD**, moy +4,22, σ 6,74, min −7,52, max +14,13.
- FAIT : sorties magic 76544 : n=19, somme **−19,18 USD**, moy −1,01, σ **14,95**, min **−41,16**, max +12,57.
  → le côté BUY (hedge) est le côté perdant et à forte variance.

## Étape 4 — ce qui reste INCONNU

- INCONNU : le **déclencheur de la première entrée** (`MSEA|1`). Position dans le range 20 barres : SELL moy 0,214 (σ 0,363, n=15, min −0,33 max 0,73), BUY moy 0,587 (σ 0,243, n=7). Dispersion trop forte pour en déduire une règle.
- INCONNU : secondes d'entrée = 0–57, aucun alignement sur une ouverture de bougie → déclenchement probablement tick, pas horloge. HYPOTHÈSE non vérifiable sans le code.
- INCONNU : condition de clôture du panier (profit cible observé entre +4,22 et +14,13 USD, mais pas de seuil stable démontré).

**Règle d'or : ne pas combler ces trous par une reconstruction plausible.**

## Étape 5 — EA écrit (2026-12-10 19:26)

- FAIT : `MQL5\Experts\Gold_ATR_M15_NoGrid.mq5` (3 879 octets) et `.ex5` (32 148 octets) créés dans
  `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\MQL5\Experts\`.
- FAIT : compilation MetaEditor — **0 erreur, 0 avertissement**, 2 682 ms (`Gold_ATR_M15_NoGrid.log`).
- FAIT : magic `20261210` vérifié libre avant écriture (0 position, 0 ordre, 0 deal historique).
- FAIT : logique codée = biais EMA50 H4, breakout 20 barres M15, SL 1×ATR14 M15 (22,76 USD mesurés plus tôt),
  TP 2×ATR, spread max 150 points, 1 position max pour ce magic, **aucun ajout, aucun grid, aucun hedge**.
- FAIT : session filter désactivé par défaut (`InpUseSession=false`) — le créneau 14:41–16:09 UTC observé
  n'est qu'une HYPOTHÈSE sur n=40 d'une seule séance, donc non codé en dur.
- INCONNU : l'EA n'est **pas attaché** au graphique et n'a **aucun backtest** → aucune affirmation de
  supériorité n'est autorisée à ce stade.

## Étape 6 — backtest du nouvel EA (2026-12-10)

- FAIT : script `%USERPROFILE%\AppData\Local\Temp\opencode\backtest_gold_atr_m15.py`, 36 240 barres M15
  (2025-06-02 → 2026-12-10) et 2 372 barres H4. Modèle Python des règles corrigées, **pas** le tester MT5.
- Hypothèses du modèle (à etiqueter) : spread fixe 0,49 USD mesuré, entry à l'ouverture de la barre suivante,
  SL prioritaire si les deux levels sont touchés dans la même barre, aucune commission ni slippage, lot 0,01 = 1 oz.
- FAIT : n=1 328 trades, 37,0 % gagnants, PF **1,069**, P&L net +536,37 USD, moyenne **+0,40 USD**
  (σ 15,15 USD, t=0,97, IC95 [−0,41 ; +1,22] USD) → **non significatif**.
- FAIT : drawdown max **295,20 USD = 212,2 %** du solde de départ 139,11 USD ; série max **15 pertes consécutives**.
- FAIT : solde ≤ 0 après **451 trades, le 2025-12-11**. Le « +536 USD » est donc théorique (capital infini).
- Découpe : in-sample PF 1,029 (t=0,34), hors-échantillon PF 1,171 (t=1,41) — ce dernier reste non significatif
  et son DD atteint 113,8 % du solde.
- **Verdict : l'EA est REJETÉ.** Il n'est pas meilleur que l'original : il détruit le compte avant de gagner.
- CORRECTION appliquée avant backtest : le breakout incluait la bougie du signal dans son propre `hi`/`lo`,
  ce qui rendait toute entrée impossible. Code corrigé et recompilé (0 erreur, 0 avertissement).

## Étape 7 — balayage des paramètres de risque (2026-12-10)

- FAIT : `sweep_gold_atr.py`, 15 combinaisons (SL 0,10/0,25/0,50/0,75/1,00 × ATR ; TP 1/2/3 × ATR),
  mêmes 36 240 barres M15, spread 0,49 USD, stops_level 40 points = 0,40 USD, lot min 0,01 (1 oz).
- FAIT : volume min du broker = **0,01** → impossible de réduire la taille par trade sous 1 oz.
- FAIT : SL plus serré = **pire**. À SL 0,10 × ATR : PF 0,582, moyenne −0,52 USD, t=−7,20, DD 731,9 %.
- Meilleur PF : SL 1,00 / TP 3,00 → PF 1,194, moyenne +1,26 USD, t=2,20, **DD 197,7 % du solde**.
- Meilleur DD : SL 0,75 / TP 3,00 → PF 1,187, moyenne +1,00 USD, t=2,06, **DD 142,2 % du solde**.
- Tests multiples : 15 combinaisons → seuil Bonferroni α=0,05/15=0,0033, t critique ≈ 2,94.
  Meilleur t observé = 2,20 → **échec après correction**. Aucun edge démontré.
- **Verdict : le risque ne peut pas être corrigé par les paramètres.** Aucune des 15 configurations ne garde
  le compte en vie (DD min 142,2 %). En l'état, l'EA ne doit pas être attaché.

## Étape 8 — tentative d'attachement au chart (2026-12-10 19:37)

- FAIT : profil actif = `KIRA_SMC_5PAIRS` (`common.ini` → `ProfileLast`). Chart GOLD-T M15 = `chart02.chr`,
  sans EA. `chart03.chr` (GOLD-T M1) porte `DRAGON PHOENIX` avec `InpComment=MSEA`, `InpMagic=76543`,
  `expertmode=5` → **lien prouvé** avec les trades observés.
- FAIT : collision détectée — `chart01.chr` (HarmonicTriTF_EA) utilise déjà le magic `20261210`.
  Magic de l'EA changé pour **76545** (vérifié : 0 position, 0 ordre, 0 deal) puis recompilé (0 erreur).
- FAIT : `chart02.chr` édité (sauvegarde `.bak_avant_gold_atr_20261210`) avec bloc
  `<expert> name=Gold_ATR_M15_NoGrid path=Experts\Gold_ATR_M15_NoGrid.ex5 expertmode=1 ...`.
  Relecture du fichier : bloc présent, magic présent.
- INCONNU / BLOQUÉ : l'API Python MetaTrader5 n'a **aucune** fonction d'attache d'EA
  (`dir(mt5)` ne montre que `DEAL_REASON_EXPERT`, `ORDER_REASON_EXPERT`, `POSITION_REASON_EXPERT`).
  Les logs du terminal ne montrent **aucune initialisation** de `Gold_ATR_M15_NoGrid` → l'EA n'est pas actif.
  L'édition du `.chr` ne prend effet qu'au rechargement du profil (GUI ou redémarrage), et peut être écrasée
  par MT5 lors d'une sauvegarde du profil.
- Action restante à l'utilisateur : recharger le profil `KIRA_SMC_5PAIRS` ou glisser l'EA depuis le Navigator
  sur le chart GOLD-T M15, avec Algo Trading activé.

## Prochaines étapes

1. Ne PAS copier le grid : conserver uniquement l'observation du timing/session, supprimer l'ajout contre position. — FAIT
2. Écrire un EA M15/M30 à SL ATR, risque fixe, 1 position max, magic dédié. — FAIT
3. Backtest avec découpe in-sample / hors-échantillon ; publier PF, drawdown, espérance, n, σ. — FAIT, ÉCHEC
4. Arrêter l'ancien bot avant tout test live (magic 76543/76544) pour éviter la collision. — À FAIRE
5. **Ne pas attacher** `Gold_ATR_M15_NoGrid.ex5` au graphique : il est rejeté par le backtest.
6. Redessiner avec un risque par trade compatible avec 139 USD de capital (SL 1×ATR = 22,76 USD = 16 % du solde,
   lot min 0,01) ou abandonner cette famille de breakout. — TENTÉ, ÉCHEC (15 configs, DD min 142,2 %).
7. Changer de famille de stratégie ou augmenter le capital avant toute nouvelle tentative. Ne pas attacher l'EA.
