# Affichage des nombres — 2.2.5

Les entiers exacts restent sans décimales. Les valeurs fractionnaires s’affichent avec deux décimales et un arrondi au plus proche ; les demi-unités sont arrondies en s’éloignant de zéro. Exemples : `1 → 1`, `0.701 → 0.70`, `0.705 → 0.71`, `1.005 → 1.01`, `12000 → 12k`, `999994 → 999.99k`.

Les suffixes existants sont conservés. L’arrondi se fait après le choix du suffixe, sans modifier la valeur des calculs. Les boutons utilisent des libellés à droite, avec un contour pour le contraste ; les valeurs longues ont une police plus petite pour rester complètes dans les icônes de 40 pixels. Les badges de qualité restent visibles. Les quantités des machines suivent la même règle dans la vue compacte.

Les infobulles de quantités, d’énergie, d’effets et de satisfaction suivent ce format. Les champs de saisie gardent leur précision pour ne pas modifier les données lorsque leur fenêtre s’ouvre.

## Vérification

Vérification de syntaxe avec `luac -p`, puis exécution de toutes les suites natives via `bash tests/run.sh suites` avec Factorio 2.1.21. Les assertions couvrent les zéros, les entiers, les valeurs fractionnaires positives et négatives, les demi-unités décimales, les changements de suffixe, les infobulles et les deux valeurs d’un bouton.

Une instance graphique séparée vérifie aussi les deux interfaces et une grille dédiée. Le rendu de la grille a été inspecté après ajustement des nombres longs. Les clics et les opérations de copie/collage sont couverts par les suites natives. La partie personnelle ouverte n’a pas été utilisée comme sauvegarde de test.

![Arrondis, suffixes et badges de qualité](images/quality/ui-2.2.5-numbers.png)

L’archive de cette version est construite à partir des fichiers enregistrés dans Git, en conservant les changements de préférences en cours hors de cette livraison. Factorio doit être complètement quitté puis relancé pour charger la nouvelle archive.
