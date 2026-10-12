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

## Cas numériques

Une configuration distincte conserve les probabilités natives, contrairement au corpus déterministe des premiers oracles. Trois scénarios sont comparés à des bilans algébriques avec une tolérance relative de `1e-6` :

- objectif peu commun à `1e-10` unité/s, en dessous de la précision d’affichage ;
- demande de 10 000 produits légendaires avec effet qualité de `0,0001`, dont la probabilité native est inférieure au seuil général de `1e-6` ;
- recyclage avec rendement déclaré de `0,9999`, pertes et sorties de qualité calculées à partir des méthodes natives.

Le premier cas échouait : le tableau résolvait le problème mais éliminait les quantités positives inférieures au seuil lors de la lecture du résultat. L’interprétation conserve maintenant les valeurs positives des plans qualité. Le seuil des plans ordinaires et les tolérances des pivots restent inchangés. Les trois scénarios passent, ainsi que toutes les suites ordinaires ; la suite qualité compte désormais quinze scénarios dans deux configurations.

## Limites de cette validation

- Les sauvegardes et les mesures couvrent les corpus décrits, pas toutes les combinaisons de mods ni les très grands plans Pyanodon.
- Les cultures/lancements, qualités cachées, chaines personnalisées, exigences multiples de machines et certains couplages de sous-étages restent dans les lots A–G à compléter.
- La réception utilisateur du panneau de sélection natif après clic et le coût GPU ne sont pas annoncés comme validés.
- La prise de contact amont et la publication restent séparées ; seul un brouillon local est préparé.

## Première série de mesures

Le [rapport des mesures](10-mesures-performance.md) compare trois tailles de chaines, avec quinze observations par taille et mode réparties sur trois processus. Il distingue génération cumulée du catalogue, résolution sans base conservée et construction GUI. Cette dernière ne mesure pas le coût GPU.

La branche ordinaire est proche de la référence sur ce corpus. La branche qualité atteint une médiane de 15,8 secondes à cent recettes : le tableau conserve de nombreuses sorties libres qui ne sont ni consommées ni demandées. Une réduction limitée de ces sorties est examinée avant de livrer l’archive d’essai ; leur bilan doit rester intégralement visible.

## Réduction vérifiée du tableau qualité

Les sorties sans consommateur ni objectif, dont le poids d’export est nul, sont retirées du tableau de l’étage principal des plans qualité comportant des objectifs de débit. Leurs quantités sont ensuite reconstruites depuis les coefficients complets et les nombres de machines résolus. Les bilans ne perdent aucune qualité. Les tableaux des plans ordinaires et des sous-étages internes restent inchangés.

Une seconde série de quinze observations par taille donne **240,536 ms** à cent recettes qualité, contre **15 798,898 ms** avant cette réduction, sur le même corpus local. Les tests de surplus contrôlent les qualités non demandées. Toutes les suites et les quatre phases de sauvegarde ont passé après ce changement. Le [rapport complet](10-mesures-performance.md) précise la méthode et les limites ; cette mesure de résolution ne constitue pas une mesure de latence utilisateur.

## Contrôle final et archive d’essai

Les suites ordinaires et les quinze scénarios qualité, dans deux configurations, passent. Le parcours graphique a été relancé : sept captures nouvelles, contrôle des exceptions tardives et inspection de la chaine minage → fonderie après réduction du tableau. Le fichier de sauvegarde de test du dépôt conserve son hash original `cb641aad6caf6652588bf1df830cb0c171b82bd6`.

L’archive **`factoryplanner_2.2.0.zip`** est créée par `python3 -B tests/validation/package.py`, dans `.git/quality-validation/artifacts/`, avec les sources du mod, les licences, les traductions locales présentes et une notice de développement. Le script ne met à jour aucun sous-module, ne publie rien et n’installe rien dans une instance personnelle. Les nouveaux libellés disposent du repli anglais.

L’intégrité ZIP et la version interne sont vérifiées. Factorio a ensuite chargé **l’archive elle-même** pour créer une carte, puis initialiser une sauvegarde contenant un joueur, sans erreur. La carte créée est aussi une archive intègre. SHA-256 de l’archive validée : `755b6d89edf888539181027451409a3e5ce8a14eceacf19a08655353a02fc592`.

Cette archive sert à une réception dans une instance séparée. Elle ne transforme pas les limites A–G en fonctionnalités validées et n’est pas une publication officielle. Le [brouillon de discussion amont](09-proposition-amont.md) est préparé, sans envoi.
