# Minage du tungstène : faux diagnostic Simplex — 2.2.22

## Cause vérifiée

L’export fourni le 16 octobre reproduit une erreur `unbounded` dans Simplex, sans exception Lua. Le plan demande 100 unités de science métallurgique ; il comprend le minage, les métaux fondus, la neutralisation de l’acide et la production électrique sur Vulcanus. Les recettes utilisent la qualité normale : le défaut ne nécessite aucun flux de qualité.

Dans une instance isolée de Factorio 2.1.22, sans la ligne de minage du tungstène, le plan satisfait sa demande. Avec cette ligne, l’ancien solveur atteint déjà la demande, puis les erreurs d’arrondi accumulées dans les mises à jour de sa décomposition LU produisent un faux cout réduit négatif. Il cherche alors à augmenter une variable de surplus et déclare le problème non borné.

## Correction ciblée

Avant de confirmer `unbounded`, Simplex recalcule la décomposition de la base courante si des mises à jour ont eu lieu depuis sa dernière factorisation complète, puis réessaie. Une base fraiche peut toujours confirmer un véritable problème non borné. Aucun changement des tolérances globales, des contraintes utilisateur ou des proportions des sous-étages.

Le correctif et les tests sont enregistrés dans le commit `a2c904d1`.

## Vérifications

Méthode : comparaison du même export avec le code précédent et le correctif, puis exécution exhaustive des suites dans des copies temporaires du mod et une instance isolée de Factorio 2.1.22. Chaque couple cas/configuration est compté une seule fois : **71 réussites, 14 configurations, 7 suites**.

- Le nouveau test échoue avec l’ancien code (`Imported plan: unbounded`) et passe avec le correctif.
- Six calculs du plan sont vérifiés : import initial, recalcul, retrait du minage, réajout, autorisation d’import du minerai et rétablissement des règles par défaut. Chaque calcul satisfait la demande de 100 sciences. Lorsque le minage sur place est requis, il fonctionne sans import de tungstène.
- Un problème mathématique réellement non borné, après un premier pivot, reste rejeté.
- La syntaxe Lua, le script de tests, le YAML de CI et les trois tests du constructeur d’archives passent.
- L’archive 2.2.22 est comparée octet par octet aux sources du mod ; les deux nouveaux tests passent aussi en chargeant cette archive dans Factorio configuré en français.

Les tests importent et recalculent le plan dans le moteur natif ; ils ne rejouent pas les clics de l’utilisateur dans sa partie. Aucune sauvegarde personnelle n’est chargée.

## Livraison

Archive immuable `factoryplanner_2.2.22.zip`, reliée au dossier des mods Factorio 2.1 par un nouveau lien symbolique versionné ; le mod reste activé. L’archive 2.2.21 est conservée, avec son empreinte inchangée.

SHA-256 de la 2.2.22 : `99e423590379ae5ef820befb9fa85dfd8d745d6c1fe0eda72733d613bac9a149`.

Il reste à quitter entièrement puis relancer la partie personnelle pour charger la nouvelle version ; cette session n’a pas été interrompue.
