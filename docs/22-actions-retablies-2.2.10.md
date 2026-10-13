# Actions rétablies — 2.2.10

Cette version applique les choix exprimés après l’inventaire des actions et raccourcis.

| Choix | Comportement livré |
|---|---|
| R1 | `Ctrl + →` sélectionne la vue suivante ; `Ctrl + ←` la précédente. Le parcours saute les vues désactivées, revient au début/à la fin et retire toute seconde vue sélectionnée. Les deux interfaces sont synchronisées. |
| R6 | « Réinitialiser » est ajouté au menu d’une machine, avec `Ctrl + clic droit`. Cette action applique les défauts existants de machine, qualité, carburant et modules, puis recalcule. Elle n’enregistre aucun nouveau défaut et reste désactivée dans une chaine archivée. |
| Pipette compacte | Clic gauche et commande pipette du jeu appellent la même action sur machines, diffuseurs, modules et objets. La touche configurée dans Factorio reste utilisée : notamment `A` dans la configuration AZERTY de test. Les qualités sont conservées. « Définir un filtre » reste au menu contextuel. |
| R5 | `Ctrl + clic gauche` ajoute une recette immédiatement dessous sur les ingrédients, coproduits et carburants concernés. L’édition de température et le collage de température des ingrédients restent au menu, sans raccourci de souris. Le collage de configuration d’un carburant est conservé. |

Le système de déplacement par prise/dépôt est conservé, conformément au choix utilisateur. La suppression, la coupe et les raccourcis des objectifs principaux ne changent pas.

R10 proposait une préférence pour afficher toutes les actions et tous les raccourcis dans l’infobulle, sans devoir ouvrir le menu contextuel. Aucun changement n’est appliqué sur ce point.

Le moteur de dispatch accepte désormais un clic et une touche pour une même action. Cela permet de conserver les deux invocations de la pipette, sans créer une seconde action ni un éditeur général de raccourcis. Le menu affiche les deux possibilités.

## Vérification

Les tests utilisent les évènements GUI et les commandes personnalisées réels de Factorio 2.1.21 dans une instance temporaire isolée. Ils couvrent le parcours dans les deux sens, le retour aux extrémités, les vues désactivées, l’absence initiale d’interface, la suppression de la seconde vue, la synchronisation des deux interfaces, la réinitialisation par clic et menu, le refus sur une archive, la conservation des défauts enregistrés, ainsi que la destination de la recette ajoutée dessous.

Les vérifications de pipette passent par les deux invocations sur machines, diffuseurs, modules, produits et ingrédients. Elles contrôlent les qualités de l’objet, de la machine et de la recette. Toutes les suites natives passent et les fichiers Lua modifiés passent `luac -p`.

Une exécution graphique séparée vérifie les menus en jeu. Ces vérifications ne couvrent pas la partie personnelle ni toutes les configurations de touches possibles.

L’archive 2.2.10 est distincte des anciennes versions. Quitter complètement Factorio puis le relancer pour charger la modification.
