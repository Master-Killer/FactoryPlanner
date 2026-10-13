# Arrondis et survol — 2.2.6

Les décimales `.00` sont supprimées après l’arrondi : `1.999999999`, `2.004` et `1.996` s’affichent comme `2`, et `999995` comme `1M`. Les autres nombres gardent deux décimales : `0.701 → 0.70`, `0.705 → 0.71`. La même règle vaut pour les infobulles et les quantités de machines.

Les libellés héritaient de la couleur noire au survol du style `label` de Factorio. Le style `fp_amount_label` fixe désormais le blanc pour les états normal, survol du parent, survol direct et clic. Le contour habituel reste identique entre les états. La propriété `parent_hovered_font_color` est décrite dans la [documentation officielle des styles de libellés](https://lua-api.factorio.com/latest/types/LabelStyleSpecification.html).

## Vérification

La syntaxe Lua et toutes les suites natives ont été vérifiées avec Factorio 2.1.21. Les cas de nombres proches d’un entier et les changements de suffixe ont été adaptés ; le test des styles vérifie explicitement les couleurs normal, survol et clic au chargement des prototypes.

La capture de l’instance graphique séparée confirme la suppression de `.00`. La simulation du pointeur est bloquée par les autorisations macOS : le survol réel du correctif n’a pas été vérifié visuellement. La correction de couleur a été contrôlée par les assertions natives des styles.

![Arrondis sans décimales inutiles](images/quality/ui-2.2.6-numbers.png)

La version inclut également le changement de préférence déjà enregistré permettant de désactiver l’affichage simultané de deux unités. Quitter complètement Factorio et le relancer pour charger la nouvelle archive.
