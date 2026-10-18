# Reproduction du dépassement d’itérations dans Factory Planner officiel

Méthode de vérification : trois imports neufs du même export par variante, dans deux processus Factorio 2.1.22 distincts. Un processus utilise Factory Planner officiel inchangé ; l’autre ajoute uniquement la reconstruction LU après les pivots dégénérés. Ces essais vérifient la reproduction et la satisfaction de l’objectif, sans mesurer les performances.

| Variante | Imports aboutissant à la limite | Imports satisfaisant l’objectif |
| --- | ---: | ---: |
| Factory Planner officiel 2.1.19 | 3 / 3 | 0 / 3 |
| Même version avec uniquement le correctif des pivots dégénérés | 0 / 3 | 3 / 3 |

## Plan réduit

- 43 recettes standard, dont des recettes de Space Age et de recyclage.
- Un objectif : **1 four en acier normal par seconde**, soit 60/min dans l’affichage initial.
- Trois pondérations : charbon **+4**, plaque de fer **+1**, circuit avancé **−1**.
- Toutes les machines et tous les modules sont de qualité normale. Aucun module qualité ni effet de qualité n’est utilisé.
- Aucun mod ajoutant des recettes n’est nécessaire. Le mod officiel `quality` reste activé parce que les extensions officielles l’utilisent ; le plan n’emploie aucune qualité supérieure.

Le plan a été réduit par suppression de groupes de recettes, puis de recettes isolées, d’objectifs, de modules et de pondérations. Dans l’ordre et avec les réglages retenus, aucune suppression supplémentaire d’une recette isolée ne préservait l’échec. **Ce résultat ne prouve pas que 43 est le minimum absolu.**

[Exporter ou réimporter le plan](plan.txt). Conserver l’ordre des recettes et les pondérations pour reproduire ce cas numérique.

## Instance séparée

L’instance est dans `.git/quality-validation/reproduction-simplex-officiel-2026-10-18/` du dépôt. Elle possède ses propres configuration, données utilisateur, dossier de mods et sauvegardes. Elle ne reprend ni le mod qualité en développement ni les autres mods personnels.

La sauvegarde chargée est `user-data/saves/simplex-officiel-demonstration.zip`. Un petit script de scénario ouvre le plan à travers l’interface publique de préférences de Factory Planner et vérifie la présence du message d’erreur. Il ne change ni les recettes ni le solveur. Le mod temporaire utilisé pour préparer la sauvegarde a été retiré physiquement du dossier des mods avant la réouverture finale.

Le dossier des mods final ne contient que l’archive `factoryplanner_2.1.19.zip` et la liste d’activation des mods officiels : base, Space Age et ses dépendances, et Factory Planner. Les **122 fichiers Lua** de cette archive ont été comparés octet par octet au tag officiel `v2.1.19`, commit `537e38231cd9521973dca4a319e4b355658f59e7` : ils sont identiques. L’empreinte SHA-256 de l’archive est `cba7e90303a7ef4b07ad63a18bc699ba5519651be431ebd28601a17f2e1ac552`.

Le journal de l’instance graphique confirme l’ouverture de l’interface avec la version 2.1.19, le statut `in_progress` et l’absence du mod de préparation. Une capture complète du rendu confirme visuellement le plan et le message rouge **Solving exceeded time limit**.

Pour relancer l’instance, exécuter [Lancer.command](Lancer.command). Le lanceur réutilise cette sauvegarde et ce répertoire de données indépendants.

## Éléments de vérification conservés

Dans le répertoire de l’instance :

- `evidence/final-export-official.log` : les trois échecs après import de l’export autonome.
- `evidence/final-export-corrected.log` : les trois réussites avec le seul correctif numérique, dans une copie de contrôle.
- `preparation.log` : création de la sauvegarde avec vérification de l’absence d’effets de qualité.
- `custom-scenario-reload.log` : réouverture sans le mod de préparation, interface affichant l’erreur attendue.
- `verification-graphique/user-data/script-output/official-simplex-reproduction.png` : capture complète de l’interface officielle. Le processus graphique de contrôle s’est fermé automatiquement. Le journal de l’instance de démonstration enregistre ensuite sa fermeture par la fenêtre ; elle peut être rouverte avec le lanceur.
