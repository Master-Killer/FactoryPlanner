# Précision de l’affichage — 2.2.7

Le réglage « Nombre maximal de décimales », dans les préférences des vues, propose uniquement `1` ou `2`. La valeur par défaut est `2`. Après l’arrondi au plus proche, les zéros finaux sont supprimés : `0.701 → 0.7`, `1.999 → 2`. Les demi-unités sont arrondies en s’éloignant de zéro.

| Valeur | Une décimale | Deux décimales |
|---|---|---|
| `0.701` | `0.7` | `0.7` |
| `0.716` | `0.7` | `0.72` |
| `1.999` | `2` | `2` |
| `12.04` | `12` | `12.04` |

Le réglage est propre à chaque joueur. Il s’applique immédiatement aux quantités affichées, aux machines, à l’énergie et aux infobulles correspondantes, dans les vues principale et compacte. Les calculs conservent leurs valeurs et les couleurs d’état gardent une précision stable, indépendante de ce réglage. Les champs de saisie gardent leur précision.

Les exports de préférences utilisent le format 7 ; les formats 5 et 6 sont acceptés et initialisent le réglage à deux décimales. Une valeur différente de 1 ou 2 est refusée à l’import. Les libellés du nouveau réglage sont disponibles en anglais et en français.

## Vérification

Toutes les suites natives ont passé avec Factorio 2.1.21. Les tests vérifient les arrondis, la suppression des zéros, le choix par la liste des préférences, l’application immédiate aux boutons et aux infobulles, l’export/import, la migration des anciens exports et le maintien d’un état de déficit malgré un pourcentage affiché arrondi à 100. Les sources Lua ont été contrôlées avec `luac -p`.

Une instance graphique séparée a produit la grille de comparaison et la fenêtre des préférences ; les captures ont été inspectées. La correction de couleur au survol de la 2.2.6 est conservée.

![Réglage et comparaison des deux précisions](images/quality/ui-2.2.7-preferences.png)

Quitter complètement Factorio et le relancer pour charger cette archive.
