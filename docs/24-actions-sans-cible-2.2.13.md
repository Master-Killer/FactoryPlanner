# Actions sans cible — 2.2.13

Pipette, Put into combinator et Open in Factoriopedia sont masquées lorsque leurs conditions de disponibilité existantes sont fausses. Le même contrôle est utilisé pour la visibilité et pour l’exécution, sans modifier les raccourcis.

Cela concerne les menus des objets, les machines pour la pipette, les recettes pour Factoriopedia, les carburants et les menus de districts, ainsi que leurs équivalents compacts. Les actions toujours disponibles sur les modules et les prototypes qui ont une entrée directe sont conservées.

Les déplacements restent visibles et grisés aux extrémités. R10 respecte automatiquement le masquage des actions sans cible.

## Validation

Syntaxe Lua et différences vérifiées. Les suites dimensions, generator, lib, quality et solver passent. La suite views passe après adaptation de ses tests : un menu sans aucune commande visible peut ne pas être créé, et les commandes toujours disponibles ne doivent pas être testées avec des conditions artificielles d’indisponibilité.

Le test parcourt les gestionnaires utilisant les trois contrôles de disponibilité et vérifie les menus avec et sans cible. Le rendu du menu réel dans une instance graphique Factorio isolée confirme l’absence des trois entrées et le maintien des deux déplacements.

L’archive 2.2.13 conserve les améliorations de 2.2.12. Quitter complètement Factorio puis le relancer.
