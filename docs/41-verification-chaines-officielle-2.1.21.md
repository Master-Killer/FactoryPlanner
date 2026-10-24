# Mise à jour 2.1.21 : explications et vérification des chaines fournies

25 octobre 2026. Ce complément précise et révise la recommandation de compatibilité générale du [premier rapport](40-evaluation-officielle-2.1.21.md).

## Méthode et portée

Neuf exports distincts conservés : les deux nouveaux exports, six cas historiques et la reproduction réduite de 43 recettes. Ils sont dédupliqués après décompression et normalisation du contenu. Deux anciens exports de recherche contiennent des prototypes qui n’existent plus dans notre branche actuelle : ils sont identifiés séparément et ne sont pas comptés comme des comparaisons de calcul réussies.

Pour chacun des **sept exports encore valides**, trois imports neufs par variante et par profil de recherche, soit **42 comparaisons appariées**. Trois variantes de diagnostic supplémentaires sont également calculées : nouveau plan électromagnétique passé à Simplex ; ancien plan électromagnétique avec recyclage complémentaire ; ancien plan avec accumulateurs contraints. En incluant ces diagnostics et les rejets des deux anciens exports invalides, le lanceur enregistre **144 observations**, dans quatre processus Factorio indépendants. Les essais préparatoires et relances ne sont pas additionnés à ces effectifs.

L’environnement est Factorio **2.1.23**, build 87750, mac-arm64, avec base, Space Age, Quality, Recycler et Elevated Rails, en instances isolées et avec `--disable-audio`. Fulgora est explicitement sélectionnée pour les plans électromagnétiques ; Vulcanus pour le plan métallurgique. Les autres plans sont placés sur Nauvis. Les exports d’usine ne transportent pas le district parent.

Les deux profils utilisent les mêmes recettes et paramètres entre variantes : toutes les technologies recherchées ; puis ce même état avec épique et légendaire désactivées et les bonus de productivité du minage et des laboratoires remis à zéro. Les recherches, mods additionnels et bonus exacts de la partie courante ne figurent pas intégralement dans ces exports ; les valeurs ne sont donc pas une promesse de reproduction exacte de l’affichage personnel.

Comparaison des objectifs, entrées externes, surplus et de chaque ligne, avec tolérance relative `10⁻⁶` et absolue `10⁻⁸`. Les identités d’objet incluent la qualité et la température. Aucun temps de calcul ou taux général de régression n’est annoncé.

**Nature de la variante testée :** ce n’est pas une fusion complète du mod. Les coefficients, qualités, contraintes de flux, correctifs numériques et modèles du fork `553521cb` sont conservés. Simplex reçoit uniquement la règle officielle permettant l’importation par défaut de tous les intermédiaires. Gaussien et séquentiel utilisent les sources officielles `ca6e3f15`, avec un adaptateur du contrat des données pour nos anciens objectifs de sortie. Aucun export étudié ne définit d’objectif d’entrée. Ce dispositif isole les changements de calcul sans confondre leur effet avec la perte de notre prise en charge des qualités.

Les sources exactes, exports et instructions sont dans le [dossier de reproduction](verification/chaines-2.1.21/README.md). La migration et l’interface d’un fork fusionné restent à valider lors de l’intégration.

## Ce que signifient les termes

### Un intermédiaire importé est un besoin extérieur à cette usine

Un intermédiaire est ici un objet à la fois produit et consommé par les recettes du plan. « Importer » signifie que le bilan de l’usine demande qu’une partie soit fournie depuis l’extérieur. Cela ne déclenche aucune livraison et ne signifie pas nécessairement un transport entre planètes.

Exemple tiré du plan électromagnétique historique : les accumulateurs peuvent être fabriqués dans l’usine puis consommés pour les packs de science. Si le calcul les autorise aussi en entrée externe, il peut demander des accumulateurs déjà fabriqués ailleurs et réduire la production locale correspondante.

### Nos contraintes Simplex sont plus générales sur les autorisations d’échange

Oui, il s’agit des réglages « Contraint », « Libre » et des directions autorisées dans notre interface Simplex. Leurs règles s’appliquent à un objet précis, avec sa qualité et sa température le cas échéant.

| Réglage | Apport extérieur | Surplus hors objectifs |
| --- | --- | --- |
| Contraint, `balance` | Interdit | Interdit |
| Libre, `free` | Autorisé | Autorisé |
| Entrée seulement, `input` | Autorisé | Interdit |
| Surplus seulement, `output` | Interdit | Autorisé |

Ces contraintes sont indépendantes des objectifs de production. La présence d’un objectif de sortie ne devient pas une autorisation de surplus illimité sous `balance`.

Le nouvel objectif officiel de consommation ajoute une autre information : **une quantité à consommer**. Par exemple, viser la consommation de 10 batteries/s ne dit pas la même chose qu’autoriser l’entrée de batteries. Nos règles sont donc plus générales pour les **directions d’échange**, mais ne remplacent pas ce nouvel objectif quantitatif. Les deux mécanismes doivent coexister ; un objectif ne doit pas annuler une interdiction de flux.

### Les « règles antérieures » ne désignaient pas une fonctionnalité supplémentaire du fork

Cette formule était trop vague. Elle recouvrait deux comportements par défaut du calcul officiel précédent :

- **Séquentiel :** une recette de consommation pouvait être arrêtée si un surplus apparu plus haut avait déjà été entièrement consommé. La nouvelle version peut utiliser le surplus d’un autre ingrédient pour dimensionner cette recette et demander l’ingrédient manquant à l’extérieur.
- **Simplex :** l’autorisation implicite d’importer un intermédiaire dépendait notamment de l’ordre des recettes. Notre fork évite en outre l’importation implicite d’intermédiaires produits dans un plan qualité, sauf autorisation explicite appropriée. L’officielle autorise désormais l’importation de tous les intermédiaires, avec une pénalité.

Il n’est pas justifié, sur cette seule base, de figer tous les anciens comportements dans un nouveau mode de compatibilité. Les réglages de flux permettent déjà d’exprimer directement une exigence de fabrication locale.

### Le séquentiel n’a pas été refait dans notre branche

Le diff de `sequential_engine.lua` entre `v2.1.19` et notre version comparée ne contient que **deux protections contre une division par zéro**. La règle sur les surplus épuisés existait dans l’officielle ; sa suppression appartient à la nouvelle mise à jour officielle. Les objectifs, sous-étages et contraintes du fork peuvent passer par des fonctions communes, mais nous n’avons pas conçu un nouveau calcul séquentiel.

**Aucun des neuf exports étudiés n’utilise le séquentiel.** Le risque synthétique signalé précédemment ne décrit donc pas un changement directement observé sur ces plans.

## Résultats sur les plans conservés

Les conclusions ci-dessous sont identiques dans les deux profils et sur les trois imports neufs de chaque combinaison.

| Export | Solveur conservé | Résultat de la comparaison ciblée |
| --- | --- | --- |
| **Nouveau : raffinage avancé + fabrique rare**, 40 lignes au premier étage | Simplex | Objectif de recherche exporté atteint, ainsi que les coffres, wagons et fours rares à 100/h chacun ; entrées, surplus et débits des lignes inchangés |
| **Nouveau : science électromagnétique**, 28 lignes | Gaussien | **100 packs/s atteints** ; mêmes entrées, surplus et débits des lignes |
| Ancien plan électromagnétique, 23 lignes | Simplex | **100 packs/s atteints**, mais modification de l’approvisionnement batteries/accumulateurs détaillée ci-dessous |
| Chaudières avec carburant qualifié au niveau principal, 8 lignes | Simplex | Objectif de recherche de 10 unités/s atteint ; résultats inchangés |
| Science métallurgique sur Vulcanus, 13 lignes | Simplex | **100 packs/s atteints** ; résultats inchangés, sans nouvel approvisionnement extérieur en minerai de tungstène |
| Ancienne fabrique rare, 37 lignes au premier étage | Simplex | Objectif de recherche de 120 unités/s et trois objectifs rares à 100/h atteints ; résultats inchangés |
| Reproduction réduite de 43 recettes | Simplex | **1 four normal/s atteint** ; résultats inchangés |

L’objectif de recherche du nouvel export rare est celui effectivement sérialisé : `147,63977234684` unités/s. Il n’est pas confondu avec celui de 120 unités/s de l’ancien export.

Les deux exports historiques de recherche générique à 90 unités/s — le plan charbon et le plan de surplus de roues dentées — référencent encore `custom-research-600` et d’anciennes recettes `impostor-research-…-600`. Ils sont déjà invalides avec notre branche actuelle. Ils ne permettent donc pas de conclure sur une nouvelle différence de calcul ; ils sont conservés dans le dossier de reproduction pour que cette limite reste explicite.

**Correction d’un diagnostic préparatoire :** un essai initial avait placé les plans électromagnétiques sur Nauvis et produit notamment un diagnostic Gaussien de dépendance linéaire. Ce résultat venait du lieu de l’essai. Sur Fulgora, les recettes ne sont plus bloquées et le nouveau plan Gaussien fonctionne. Le diagnostic initial ne doit pas être attribué à la mise à jour ni au plan fourni.

## Le changement concret : des accumulateurs viennent désormais de l’extérieur

Dans **l’ancien plan électromagnétique**, le résultat est :

| Quantité | Notre calcul actuel | Avec la nouvelle autorisation implicite d’importation | Même variante, accumulateurs `balance` |
| --- | ---: | ---: | ---: |
| Packs électromagnétiques produits, /s | 100 | 100 | 100 |
| Batteries à fournir de l’extérieur, /s | 0,530456709 | **0** | 0,530456709 |
| Accumulateurs à fournir de l’extérieur, /s | **0** | **0,159137013** | **0** |

La recette locale d’accumulateurs reste utilisée, mais un peu moins. Le calcul remplace le complément d’approvisionnement en batteries par des accumulateurs déjà fabriqués. Ce n’est pas une disparition de matière et l’objectif de science reste satisfait. **En revanche, construire la chaine en continuant à fournir seulement les anciens ingrédients ne correspondrait plus au nouveau bilan annoncé.**

Les entrées d’énergie et deux lignes changent aussi : fabrication des accumulateurs et recyclage des plaques de fer. Les autres écarts ne dépassent pas la tolérance de comparaison.

La seule contrainte `balance` sur `item/accumulator`, ajoutée dans une **copie de diagnostic**, rétablit la fabrication locale et les mêmes besoins externes que précédemment. Notre mécanisme actuel suffit donc à imposer cette intention. Aucune contrainte n’a été ajoutée à l’export original ni à la partie personnelle.

Deux autres contrôles sont cohérents avec ce résultat : passer le nouvel export Gaussien à Simplex atteint aussi 100 packs/s sans différence entre les variantes ; compléter le recyclage de l’ancien plan par les recettes de circuits électroniques et de plastique et contraindre les trois produits amont atteint également 100 packs/s, mais autorise encore l’apport d’accumulateurs tant que ce dernier flux n’est pas contraint.

## Recommandation révisée

**Conserver les qualités et nos contraintes de flux ; intégrer le nouveau modèle de données et les objectifs d’entrée ; éviter d’ajouter d’emblée une règle générale de conservation de tous les anciens calculs.**

Les deux nouveaux exports ne montrent pas de rupture de calcul dans la comparaison ciblée. L’ancien plan électromagnétique montre en revanche un changement d’approvisionnement réel, que nos contraintes existantes savent empêcher. Cette différence doit être présentée comme un choix de flux, pas comme une raison suffisante pour maintenir deux modes de calcul persistants.

Pour l’intégration, les priorités restent : migration des sauvegardes et exports `2.2.x`, conservation des identités par qualité, priorité des contraintes explicites sur les nouveaux objectifs et comparaison des résultats de ces plans après fusion complète. Les paramètres laissés par défaut doivent être expliqués : ils autorisent les choix du solveur et ne signifient pas nécessairement « fabriquer tous les intermédiaires sur place ».

Aucun fichier du mod, aucune installation et aucune sauvegarde personnelle n’ont été modifiés par cette vérification. Les changements expérimentaux concernent uniquement les copies temporaires des instances de test.
