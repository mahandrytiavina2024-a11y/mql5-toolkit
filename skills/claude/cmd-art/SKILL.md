---
name: cmd-art
description: Dessine une photo (jpg/png/webp/bmp) dans le terminal/CMD en demi-blocs truecolor ou caractères ASCII. Utiliser quand l'utilisateur veut afficher une image dans une console Windows.
---

# cmd-art — photo → CMD

Un seul fichier : `photo2cmd.py`.

## Commande

```
py "%USERPROFILE%\.claude\skills\cmd-art\photo2cmd.py" "C:\chemin\photo.jpg" --width 100
```

Raccourci Bureau : glisser la photo sur `CMD-ART-Photo.bat`.

## Options

- `--width N` : largeur en caractères (défaut 100).
- `--height N` : hauteur en lignes (défaut : hauteur du terminal - 1).
- `--mode half|ascii` : `half` (défaut, demi-blocs `▀` truecolor, 2 pixels par ligne) ou `ascii` (rampes de caractères colorées).

## Dépendance

Python 3.8+ et Pillow (`py -m pip install pillow`). Aucun autre fichier, aucun ffmpeg.
