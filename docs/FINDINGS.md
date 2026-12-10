# FINDINGS — synthèse chiffrée

Période : 2026-12-10. Source : API Python `MetaTrader5` interrogée en lecture seule sur un compte démo.
Étiquettes : **FAIT** = vérifié dans la session ; **HYPOTHÈSE** = plausible non vérifié ; **INCONNU** = non déterminé.

## 1. Empreinte du bot observé

**FAIT** : 72 deals, 40 entrées, 32 sorties. Magics `76543` (SELL) et `76544` (BUY). Aucun SL/TP sur les positions ouvertes. Lots 0,01 → 0,02 → 0,03.

**FAIT** : equity 87,38 USD pour balance 139,11 USD → floating −51,73 USD = **−37,2 %** (instantané, pas un drawdown complet).

**FAIT** : le fichier `DRAGON PHOENIX.ex5` est attaché au chart GOLD-T M1 du profil actif avec `InpComment=MSEA` et `InpMagic=76543`. Le lien avec les trades est établi.

### Pas de grille

| Transition | n | dP moyen | écart-type | dP/ATR14 moyen |
|---|---|---|---|---|
| MSEA\|1 → \|2 (SELL) | 5 | +4,044 USD | 0,361 | +0,844 |
| MSEA\|2 → \|3 (SELL) | 2 | +8,135 USD | 0,177 | +1,710 |
| MSEA\|1 → \|2 (BUY) | 3 | −4,183 USD | 0,093 | −0,694 |
| MSEA\|2 → \|3 (BUY) | 2 | −7,835 USD | 0,318 | −1,681 |

**FAIT** : `dP` serré (σ ≈ 0,36 sur n=8) alors que `dP/ATR` varie de 0,58 à 2,21 → le pas est **fixe en USD**, pas ATR. Signe toujours contre la position.

### Résultats par côté

| Magic | n | Somme | Moyenne | σ | Min | Max |
|---|---|---|---|---|---|---|
| 76543 (SELL) | 13 | +54,87 USD | +4,22 | 6,74 | −7,52 | +14,13 |
| 76544 (BUY / hedge) | 19 | −19,18 USD | −1,01 | 14,95 | −41,16 | +12,57 |

**FAIT** : le côté hedge est le côté perdant et à forte variance.

### Ce qui reste inconnu

- **INCONNU** : déclencheur de `MSEA|1`. Position dans le range 20 barres : SELL moy 0,214 (σ 0,363, n=15), BUY moy 0,587 (σ 0,243, n=7). Dispersion trop forte.
- **INCONNU** : secondes d'entrée entre 0 et 57, aucun alignement sur une ouverture de bougie.
- **INCONNU** : seuil de clôture du panier (profits observés de +4,22 à +14,13 USD, aucun seuil stable démontré).

## 2. EA candidat et backtest

**FAIT** : `Gold_ATR_M15_NoGrid` — biais EMA50 H4, breakout 20 barres M15, SL 1×ATR14 M15, TP 2×ATR, spread max 150 points, une position max, aucun ajout ni hedge. Magic 76545.

**CORRECTION** : une première version comparait le close au `hi` incluant la propre bougie du signal, rendant toute entrée impossible. Corrigée et recompilée avant mesure.

**FAIT** (36 240 barres M15, 2025-06-02 → 2026-12-10) :

| Métrique | Valeur |
|---|---|
| Trades | 1 328 |
| Win rate | 37,0 % |
| Profit factor | 1,069 |
| Espérance | +0,40 USD (σ 15,15 ; t=0,97 ; IC95 [−0,41 ; +1,22]) |
| Drawdown max | 295,20 USD = **212,2 %** du capital |
| Série max de pertes | 15 |
| Ruine | après 451 trades, le 2025-12-11 |

Découpe : in-sample PF 1,029 (t=0,34), hors-échantillon PF 1,171 (t=1,41) — non significatifs.

## 3. Balayage des paramètres

15 combinaisons (SL 0,10/0,25/0,50/0,75/1,00 × ATR ; TP 1/2/3 × ATR). Lot min du broker = 0,01 (1 oz), donc impossible de réduire le risque par trade sous ~1,10 USD + spread.

| Configuration | PF | Moyenne | t | DD / capital |
|---|---|---|---|---|
| SL 0,10 / TP 1 | 0,582 | −0,52 USD | −7,20 | 731,9 % |
| SL 0,50 / TP 3 | 1,074 | +0,30 USD | +0,81 | 226,9 % |
| SL 0,75 / TP 3 | 1,187 | +1,00 USD | +2,06 | **142,2 %** |
| SL 1,00 / TP 3 | 1,194 | +1,26 USD | +2,20 | 197,7 % |

**FAIT** : serrer le SL aggrave le résultat. Meilleur DD = 142,2 % du capital → le compte meurt quand même. Meilleur t = 2,20, sous le seuil de Bonferroni 2,94.

## Verdict

**Le risque ne peut pas être corrigé par les paramètres.** Aucune des 15 configurations ne préserve le capital. Le breakout M15 n'est pas exploitable avec 139,11 USD de capital au lot minimum autorisé. L'EA candidat est rejeté et ne doit pas être attaché à un compte réel.
