# Observations natives comparées

Méthode : neuf scénarios déterministes, trois solveurs, quatre révisions ; une observation par combinaison, soit 108 observations distinctes. Ce sont des sondes ciblées et non un échantillon statistique des plans des joueurs. Aucune mesure de performance. Factorio 2.1.23, base seule, mêmes prototypes synthétiques pour chaque révision.

Chaque cellule donne : objectif réalisé ; débit de la recette `second` ; import de A ; statut. Les débits sont en unités ou fabrications par seconde. `nil` signifie absence d’erreur du solveur.

| Solveur | Scénario | 2.1.19 | Après suppression de la catégorie | 2.1.21 | Notre branche |
| --- | --- | --- | --- | --- | --- |
| sequential | coproducts | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| sequential | single_consumer | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| sequential | disjoint_consumers | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| sequential | exhausted_shared | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 10 / 10 / nil | 1 / 0 / 0 / nil |
| sequential | reverse_order | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| sequential | priority_exhausted | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| sequential | priority_available | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 10 / 10 / nil | 1 / 0 / 0 / nil |
| sequential | ordinary_chain | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| sequential | blocked_internal_supply | 1 / 1 / 1 / nil | 1 / 1 / 1 / nil | 1 / 1 / 1 / nil | 1 / 1 / 1 / nil |
| simplex | coproducts | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| simplex | single_consumer | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| simplex | disjoint_consumers | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| simplex | exhausted_shared | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| simplex | reverse_order | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| simplex | priority_exhausted | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| simplex | priority_available | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| simplex | ordinary_chain | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| simplex | blocked_internal_supply | 0 / 0 / 0 / nil | 0 / 0 / 0 / nil | 1 / 1 / 1 / nil | 0 / 0 / 0 / nil |
| gaussian | coproducts | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| gaussian | single_consumer | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced |
| gaussian | disjoint_consumers | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| gaussian | exhausted_shared | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| gaussian | reverse_order | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| gaussian | priority_exhausted | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| gaussian | priority_available | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil | 1 / 10 / 0 / nil |
| gaussian | ordinary_chain | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil | 1 / 0 / 0 / nil |
| gaussian | blocked_internal_supply | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced | 0 / 0 / 0 / free_items_unbalanced |

Le statut `free_items_unbalanced` du scénario `single_consumer` avec Gaussien est présent dans les quatre révisions. Il ne constitue pas une régression de la 2.1.21.

Les journaux complets sont dans [journaux](journaux/). Les probes construisent de vrais objets Factory/Line/Machine et appellent `solver.update` dans Factorio. Ils enregistrent les résultats ; les compteurs `FPTEST_RESULT 1 0` confirment l’exécution du collecteur, pas 108 assertions de non-régression.
