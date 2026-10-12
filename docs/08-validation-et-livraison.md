# Lot H — Validation et préparation de la version d’essai

Ce document consigne les validations de la version de développement **2.2.0**, basée sur l’officielle **2.1.18**. Il ne désigne pas une publication amont. Le minage avec modules de qualité reste obligatoire.

## Sauvegardes réelles et migration

Méthode : quatre processus Factorio indépendants, avec serveurs liés à `127.0.0.1`, sans visibilité publique ni LAN. Le premier utilise les sources du tag officiel `f4cc3fea9fd6badd1b073214bc7d0ba7a0723461` ; les suivants utilisent la branche qualité. Chaque phase écrit une sauvegarde réelle avec `server_save`, attend une archive intègre et arrête son processus avant la suivante. Les copies de mods sont temporaires ; aucune sauvegarde personnelle n’est chargée.

| Phase | Contrôle | Résultat |
| --- | --- | --- |
| Officielle 2.1.18 | Trois plans ordinaires, un par solveur ; les anciens objectifs et recettes n’ont pas de champ qualité. | Référence sauvegardée. |
| Passage à 2.2.0 | Validité, qualités normales, objectifs, nombres de machines et besoins externes identiques aux références ; ajout de plans qualifiés et de minage avec module qualité. | Conforme. |
| Réouverture | Même code et mêmes prototypes que la phase précédente ; qualités, mode futur, modules du minage et résultats conservés avant et après recalcul. | Conforme. |
| Qualité retirée | Retrait d’un prototype de qualité de test ; plan concerné invalide, nom de qualité conservé, autres plans utilisables. | Conforme, sans déclassement silencieux. |

La comparaison est déterministe, avec une tolérance relative de `1e-8` pour les résultats numériques. Ce corpus valide les parcours décrits ; il ne représente pas toutes les sauvegardes et combinaisons de mods existantes.

Commande reproductible :

```sh
FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio' \
python3 tests/validation/persistence.py
```

L’installation exécutée est Factorio **2.1.21 mac-arm64**. Les journaux et un rapport Markdown sont conservés dans `.git/quality-validation/` ; les sauvegardes sont dans l’instance dédiée sous `.git/factorio-instances/`. Le mode benchmark n’a pas produit l’autosauvegarde demandée lors d’une sonde ; il ne sert donc pas de preuve de persistance. La sonde `--until-tick` a réécrit son fichier d’entrée : le fichier de test du dépôt a été restauré et son hash vérifié. Le lanceur définitif utilise exclusivement une copie temporaire de ce fichier d’entrée.

## Contrôles restant à consigner

- Cas numériques : faible probabilité, petit débit, grande demande et recyclage presque sans pertes.
- Mesures prises dans Factorio, sur plusieurs tailles de plans et comparées à la référence officielle.
- Non-régression finale et archive d’essai identifiée, avec ses limites.
- Note de contribution à discuter avec le mainteneur ; aucun message ni publication automatique.
