# Actions contextuelles et infobulles — 2.2.11

La règle retenue distingue une commande hors contexte d’une commande temporairement bloquée.

| Commande | Présentation | Motif |
|---|---|---|
| Move left / Move right | Les deux restent visibles, grisés à l’extrémité correspondante | Garder une paire stable et prévisible |
| Edit fuel | Uniquement sur les carburants | La commande concerne ce type d’objet |
| Prioritize | Masquée avec Simplex et Gaussian | Seul le solveur séquentiel prend cette action en charge |

Cette recommandation rejoint la distinction du [guide historique Microsoft sur les menus contextuels](https://learn.microsoft.com/en-us/windows/win32/uxguide/cmd-menus) : retirer les actions sans rapport avec le contexte, conserver certaines commandes attendues et les ensembles liés en les désactivant.

## R10

La préférence « Afficher toutes les actions dans les infobulles » est activée par défaut dans cette version personnelle. Les infobulles indiquent les actions actuellement disponibles et leurs raccourcis. Une action sans raccourci indique « Menu contextuel ». Désactiver la préférence rétablit l’aide concise. Le menu conserve les commandes temporairement bloquées et leur explication.

La préférence est conservée après rechargement et dans les exports ; les formats précédents acceptés sont migrés. Sa modification renouvelle les infobulles déjà consultées.

La capture fournie est celle de 2.2.9 : le raccourci Control + Left-click pour Add recipe below a été rétabli en 2.2.10.

## Vérification

Les suites dimensions, generator, lib, quality, solver et views passent avec les seuls changements de cette livraison. Les tests ciblés vérifient les menus selon le solveur et la position, les commandes propres aux carburants, l’aide détaillée, sa désactivation, ses caches, son export et sa migration. La syntaxe Lua a été vérifiée.

Dans une instance graphique Factorio isolée, le menu réel confirme la présence des deux déplacements et le déplacement gauche grisé au début de liste. Le texte localisé de l’aide est également rendu dans un panneau de test ; cela ne constitue pas une inspection d’une infobulle réelle au survol dans une sauvegarde de l’utilisateur.

Les modifications locales distinctes du sélecteur de qualité sont exclues de l’archive et préservées dans le dépôt. L’archive est construite à partir des fichiers commités avec le script de préparation du projet.

Quitter complètement Factorio puis le relancer pour charger 2.2.11.
