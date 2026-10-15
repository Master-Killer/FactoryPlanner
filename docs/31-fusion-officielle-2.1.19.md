# Fusion de Factory Planner 2.1.19 — développement 2.2.18

Le tag officiel `v2.1.19`, publié le 15 octobre 2026, est intégré dans `feature/quality` par une fusion qui conserve l’historique du fork. La version de développement devient **2.2.18**, avec **Factorio 2.1.22 minimum**.

## Références et choix d’intégration

| Référence | Commit |
| --- | --- |
| Branche avant fusion | `00c15711b762832044ac3fae09a233e0de5cbdfb` |
| Version officielle 2.1.19 | `537e38231cd9521973dca4a319e4b355658f59e7` |
| Ancêtre commun, version officielle 2.1.18 | `f4cc3fea9fd6badd1b073214bc7d0ba7a0723461` |
| Sauvegarde locale | `backup/quality-avant-2.1.19-20261015` |

Le tag annoté `v2.1.19` désigne le même commit que `upstream/master` au moment de la récupération. Les sous-modules `locale` et `scripts` conservent leurs références antérieures. Le dossier local non suivi `.idea/` est conservé hors du commit.

La fusion reprend les pondérations Simplex, la détermination dynamique du rôle des recettes dans le calcul séquentiel, les corrections de températures pour Factorio 2.1.22, les corrections d’arrondi, de calcul et de saisie numérique, ainsi que les nouveaux tests officiels.

## Adaptations du fork

- Les contraintes d’import et de surplus par qualité restent actives. Les pondérations officielles modifient les couts des flux autorisés. Un poids défini sur un objet s’applique aussi à ses variantes de qualité.
- Le bas de page conserve les contrôles de flux et affiche les pondérations officielles au-dessus. Les raccourcis locaux et les nombres formatés sont préservés.
- Le champ persistant `Recipe.production_type` est supprimé conformément au nouveau modèle officiel. Le choix produire/consommer du sélecteur de recettes sert toujours à rechercher une recette adaptée à l’objet sélectionné.
- La qualité des recettes reste conservée dans les sauvegardes et les exports. Le sélecteur direct dépend de la capacité de la machine à améliorer la qualité ; le réglage avancé reste disponible sur les autres machines.
- La migration officielle est également enregistrée au seuil **2.2.18** : une sauvegarde de développement 2.2.17 serait sinon considérée comme déjà plus récente que 2.1.19 et conserverait des étages sans `simplex_item_weights`.
- Les rapports de calcul d’un sous-étage peuvent contenir un débit nul. Les nouvelles divisions du solveur séquentiel sont protégées contre `0 / 0`, qui produisait des quantités invalides puis une erreur d’affichage dans le test des objectifs par nombre de machines.

## Vérifications

**Méthode de comptage :** exécution complète des six suites dans Factorio **2.1.22, build 87719, mac-arm64**. Chaque couple cas/configuration est compté une fois à partir des résultats individuels du journal final ; les relances de diagnostic et la vérification graphique sont exclues de ce total. Résultat : **69 cas réussis dans 13 configurations**, dont **23 cas de qualité**. Ce nombre ne mesure pas la couverture du code.

| Suite | Cas réussis | Configurations |
| --- | ---: | ---: |
| dimensions | 1 | 1 |
| generator | 7 | 2 |
| lib | 19 | 1 |
| quality | 23 | 2 |
| solver | 2 | 1 |
| views | 17 | 6 |

La syntaxe de tous les fichiers Lua de `modfiles/` et `tests/` a été contrôlée avec `luac -p`. Les trois tests existants du contrat d’archive passent également. Le contrôle des espaces tient compte des fins de ligne CRLF déjà présentes dans les fichiers Simplex.

Le nouveau cas `testQualityWeights` vérifie le choix entre deux recettes produisant des plaques rares, le changement de solution après modification du poids, la conservation d’un objectif qualifié contraint, l’indépendance des clones, les exports/imports, la migration d’un export marqué 2.2.17, la présence simultanée des deux groupes de contrôles et les clics d’augmentation/diminution.

Les sauvegardes ont été vérifiées dans des serveurs locaux isolés, avec écriture d’une sauvegarde réelle, contrôle de son archive et arrêt du processus à chaque phase :

- parcours officiel **2.1.19 → 2.2.18**, réouverture, puis retrait d’une qualité de test : quatre phases réussies ; rapport `.git/quality-validation/fp-quality-persistence-_1lub0u8/report.md` ;
- rechargement d’une copie d’une sauvegarde de développement **2.2.16 → 2.2.18** : une phase réussie ; rapport `.git/quality-validation/fp-quality-persistence-na397g9s/report.md`.

Le rendu natif du cas de pondération a été capturé dans une instance graphique isolée, puis l’image a été ouverte et vérifiée : pondération `-2`, badges rares, sélecteurs de qualité et contrôles de flux sont visibles ensemble.

![Pondérations officielles et contrôles de flux qualifiés](images/quality/ui-2.2.18-simplex-weights.png)

Les journaux de cette intégration sont regroupés dans `.git/quality-validation/merge-2.1.19/`.

## Limite reproduite pendant l’intégration

Un cas supplémentaire avec deux recettes alternatives consommant respectivement du minerai de fer rare et du minerai de cuivre rare, et un import de cuivre explicitement interdit, renvoie `no_solution` alors que l’alternative au fer devrait être utilisable. Ce résultat a été reproduit dans deux lancements isolés : avec les fichiers `simplex_engine.lua` et `SimplexTableau.lua` d’avant fusion, puis avec leurs versions fusionnées, sans pondération personnalisée. Les autres fichiers sont ceux de l’intégration dans les deux comparaisons : cette vérification isole les fichiers de calcul Simplex, elle ne constitue pas une exécution complète de l’ancienne version.

Ce beugue préexistant aux changements de ces fichiers Simplex reste à corriger séparément. Les journaux `previous-simplex-probe.log` et `merged-simplex-probe.log` et le cas `constraint-probe.lua` permettent de le reproduire. Les tests de contraintes de flux déjà présents et le nouveau test de pondération passent ; ils ne couvrent pas toutes les configurations possibles de recettes alternatives.

## Archive et périmètre

Archive générée et contrôlée : `.git/quality-validation/artifacts/factoryplanner_2.2.18.zip`.

SHA-256 : `a931642b44c2922984ca56840192a6cbc3723b41a19761f9653dc84e8219edc6`.

L’installation personnelle et les sauvegardes de partie n’ont pas été modifiées. La vérification graphique porte sur une instance de test ; aucune validation sur la partie personnelle n’est revendiquée. Aucun push ni publication n’a été effectué.
