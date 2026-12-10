# Indicateurs — contenu et exclusions

## Inclus (sources `.mq5`, autonomes)

| Fichier | Rôle |
|---|---|
| `HarmonicPlan.mq5` | Détecteur Gartley / Bat / Butterfly / Crab, PRZ + plan entrée/SL/TP/RR. Lecture seule, aucun ordre. |
| `SMC_Zones_Pro.mq5` | v1.10 — SMC/ICT, affichage seul, exports JSON. |
| `SMC_Zones_Pro_V2.mq5` | v2.00 — moteur 1.10 + modèle sweep → déplacement → CHoCH → OB. |
| `SMC_Zones_Pro_Context.mq5` | Contexte multi-timeframe. |
| `SMC_Zones_Pro_Figures.mq5` | Figures de price action. |
| `SMC_Zones_Pro_Visual.mq5` | Visualisation. |
| `Attach_SMC_Zones_Pro.mq5` | Script d'attache des indicateurs au graphique. |

FAIT : aucun de ces fichiers n'a de `#include`, aucun ne contient de secret, d'identifiant de compte, de chemin local ni d'URL.

## Exclus volontairement

| Fichier | Raison de l'exclusion |
|---|---|
| `HarmonicSignalAlerts.mq5` | **Tiers** : en-tête « Copyright 2026, Allan Niñal » et `SPDX-License-Identifier: LicenseRef-PolyForm-Noncommercial-1.0.0`. Publication non autorisée sans accord. |
| `harmonic-pattern-finder-v3-indicator.ex5` | Binaire tiers sans source. |
| `*By TFlab.ex5`, `yakuzza-*.ex5`, `MDZ Price Action`, `Judas Swing` | Binaires tiers, licence inconnue. |
| Exemples MetaQuotes (`MACD.mq5`, `RSI.mq5`, etc.) | Propriété intellectuelle de MetaQuotes. |
| Tous les `.ex5` | Binaires compilés — déjà exclus par `.gitignore`. |

## À confirmer avant le push

Les en-têtes de `HarmonicPlan.mq5` (« compagnon pédagogique — lecture seule ») et de la famille `SMC_Zones_Pro` (« SMC Zones Pro ») ne mentionnent pas de licence tierce. **Si l'un de ces fichiers a été acheté, téléchargé ou fourni par un tiers, retire-le du dossier `indicators/` avant de publier.**

En cas de doute, garde le dépôt **privé** : la publication publique d'un code dont tu n'es pas l'auteur peut violer sa licence.
