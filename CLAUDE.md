# Notes de version Factorio

- Écrire les notes en anglais dans `modfiles/changelog.txt`. Toute version, y compris dans l’historique importé, commence par une ligne de **99 tirets ASCII** immédiatement suivie de `Version: X.Y.Z`.
- Utiliser deux espaces devant une rubrique terminée par `:`, quatre espaces avant `- ` pour une entrée et six pour sa continuation. Éviter les tabulations, les espaces finaux et les versions dupliquées.
- Garder le modèle `Version: 0.00.00` dans les sources seulement. `python3 -B tests/validation/package.py` le retire et contrôle les séparateurs du contenu livré. Ne jamais inclure ce modèle dans un ZIP Factorio.
- Vérifier l’historique dans l’onglet des notes du gestionnaire de mods avec le ZIP final. Consulter `factorio-current.log` et rechercher `Failed to parse changelog`. Le chargement du mod seul ne vérifie pas cet onglet.

[Format officiel de Factorio](https://lua-api.factorio.com/latest/auxiliary/changelog-format.html)
