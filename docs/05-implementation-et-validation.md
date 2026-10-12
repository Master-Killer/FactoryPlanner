# Implémentation et validation

Base : Factory Planner 2.1.18, branche `feature/quality`. Première livraison ciblée : **Simplex uniquement** pour les flux qualifiés.

## Oracle moteur — 12 octobre 2026

Exécution avec **Factorio 2.1.21 mac-arm64**, installation existante, données de test isolées dans `.git/factorio-instances/FactoryPlanner-quality`. Aucun mod installé dans une instance de partie ; les suites utilisent des copies temporaires du mod et la sauvegarde de test du dépôt.

Les suites préexistantes ont passé avant modification des calculs. Le lanceur a été corrigé pour un chemin d’exécutable contenant des espaces et pour le dossier de données d’une application macOS.

La nouvelle suite `quality` active le mod officiel quality. Un contrôle contient six recettes et six machines réelles, avec un effet de qualité garantissant un saut et des probabilités de chaine nulles. Chaque machine a effectué **50 fabrications** avant les assertions au tick 600. Ce protocole déterministe vérifie l’ordre des règles ; il ne mesure pas des probabilités faibles.

| Règle du produit, recette normale | Résultat constaté |
| --- | --- |
| Minimum rare | Épique |
| Maximum normal | Normal |
| Décalage +1 | Rare |
| Décalage −1 | Peu commun |
| Non affecté par le tirage | Normal |
| Aucun ajustement | Peu commun |

Composition confirmée sur ces cas : **résoudre la qualité de base du produit, appliquer le tirage depuis cette qualité, puis borner les sorties**. Le décalage est déjà résolu dans la qualité de base ; il ne faut pas le réappliquer après le tirage. `affected_by_quality=false` conserve la qualité de base sans tirage.

Commande reproductible depuis le dépôt :

```sh
FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio' \
FACTORIO_USERDATA=/private/tmp/fp-quality-no-user-config bash tests/run.sh suite quality
```

Les effets négatifs, chaines disjointes, productivité et recettes synthétiques nécessitent leurs cas supplémentaires. Ce premier résultat ne constitue pas encore le support utilisateur de la qualité.

## Identité et persistance

Les objectifs, références de recettes, résultats simples et objets de district portent maintenant une référence de qualité. Les clés ordinaires restent inchangées ; les clés qualifiées distinguent les flux et préservent les noms contenant des séparateurs. Les bilans de district ne compensent plus deux qualités différentes du même objet.

La suite qualité vérifie l’aller-retour des clés, leur réduction séparée, la sérialisation d’objectifs/recettes, l’import ancien interprété comme normal et l’invalidation d’une qualité explicite disparue. Les suites de bibliothèque et de solveur ordinaires sont utilisées pour la non-régression. Le calcul et les actions d’interface nécessitent encore leurs adaptations.
