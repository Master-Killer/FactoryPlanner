# Accès aux contrôles des flux — 2.2.19

La version **2.2.19** rétablit l’accès aux contraintes de flux sur les longues chaines de production, y compris pour un objet absent de la rangée de suggestions du bas de page.

## Corrections

La liste « All items » réserve maintenant la hauteur des lignes de boutons qu’elle contient, dans la limite existante de 120. Elle reste visible lorsque le tableau de production remplit la fenêtre. La hauteur se réduit avec la recherche et les filtres ; une liste vide ne réserve pas de lignes de boutons inutiles.

Le menu de sens du flux retrouve l’objet sélectionné dans l’ensemble des flux du plan. Son ouverture ne dépend plus des objets configurés, de la dernière recette ou des premières suggestions. Un clic droit suffit, sans clic gauche préalable qui modifierait la contrainte.

Les changements de fonctionnement se limitent à `modfiles/ui/main/solver_bar.lua`. Les règles du solveur et les poids restent identiques à ceux de la 2.2.18.

## Vérifications

**Méthode de comptage :** exécution complète des six suites du dépôt dans Factorio **2.1.22, build 87719, mac-arm64**. Chaque couple test/configuration est compté une fois à partir du journal final, sans additionner les relances ciblées ou les validations graphiques. Résultat : **69 cas distincts réussis dans 13 configurations**, dont **23 cas de qualité**. Ce comptage ne mesure pas la couverture du code.

Le test `testQualityFlowConstraints` vérifie désormais qu’un objet présent seulement dans la liste complète ouvre son menu au clic droit, conserve son réglage initial et referme son menu au second clic droit. Le scénario de grande liste vérifie également qu’une hauteur visible est réservée.

La syntaxe de tous les fichiers Lua de `modfiles/` et `tests/` est contrôlée avec `luac -p`. `git diff --check` ne relève pas de problème.

## Validation graphique de l’archive avec l’export utilisateur

Une instance graphique isolée charge directement **l’archive 2.2.19**, avec Base, Space Age, Qualité et Recycler. L’export fourni dans la conversation est importé ; les recherches de cette instance sont débloquées. Les autres mods de confort de la partie ne sont pas chargés et les débits de cette instance ne sont pas annoncés comme ceux de la partie personnelle.

Le contrôle vérifie les roues normales, peu communes et rares. Pour chaque qualité, le clic droit ouvre son menu alors que l’objet est absent des suggestions compactes ; ouvrir le menu ne configure pas le flux. Pour les roues rares, choisir « Constrained » par le menu annule le surplus extérieur et le plan reste calculable. La grille et les menus ont été vérifiés sur les captures natives suivantes.

![Menu accessible avant tout réglage explicite](images/quality/ui-2.2.19-default.png)

![Roues rares contraintes et bilan extérieur nul](images/quality/ui-2.2.19-constrained.png)

Le processus de validation termine normalement. Les journaux et le scénario de l’export sont conservés dans `.git/quality-validation/release-2.2.19/`. Un premier lancement utilisait un chemin relatif vers la sauvegarde de test et s’est arrêté avant son chargement ; le parcours validé utilise son chemin absolu et a été rejoué intégralement.

## Archive et installation

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.19.zip`.

SHA-256 : `7ffb8593815fdddb48780ff319003c63ace4f9335c575ffc60304523330a02ce`.

Le contrat `tests/validation/package.py` a généré et contrôlé le ZIP. Les fichiers du mod, les licences et les traductions de l’archive correspondent aux sources attendues par ce contrat.

Le lien `/Users/francoisdevemy/Applications/Factorio 2.1/user-data/mods/factoryplanner_2.2.19.zip` pointe vers cette archive. Sa cible, sa version et son empreinte ont été vérifiées ; `factoryplanner` est activé dans `mod-list.json`. Les archives et liens des versions précédentes sont conservés.

Quitter complètement Factorio puis le relancer pour charger la 2.2.19 dans l’instance personnelle. Celle-ci et ses sauvegardes n’ont pas été ouvertes ou arrêtées par cette validation. Aucun push ni publication n’a été effectué.
