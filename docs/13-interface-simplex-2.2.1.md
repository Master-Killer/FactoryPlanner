# Interface Simplex — version 2.2.1

L’interface des choix de flux est terminée pour le périmètre retenu : bas de page, modifications immédiates et Simplex seul pour la qualité. Les choix portent sur un objet et sa qualité, indépendamment des autres qualités du même objet.

## Utilisation

- **Clic gauche sur un objet** : alterner entre équilibré et libre, avec recalcul immédiat.
- **Clic droit** : ouvrir la ligne secondaire pour choisir équilibré, libre, apport seulement, surplus seulement ou le comportement par défaut. Aucun bouton de validation.
- **Tous les objets** : ouvrir une liste compacte avec recherche par nom traduit, nom interne ou qualité ; filtrer tous les flux, les apports, les surplus ou les réglages explicites.
- Les objets de la dernière recette et les choix déjà configurés restent accessibles. Un réglage inactif est conservé ; les contrôles restent modifiables après un échec du calcul.
- La ligne secondaire affiche le bilan externe dans les unités courantes. En cas d’échec, elle indique que le résultat est indisponible, sans présenter un ancien débit comme un nouveau résultat.

La recherche conserve son champ pendant la saisie et ne relance pas le solveur. La liste se répartit sur plusieurs lignes et défile verticalement dans une hauteur limitée.

## Rendu vérifié dans Factorio

Trois captures natives de Factorio 2.1.21 montrent la barre compacte, le choix de direction et la recherche ouverte. Le scénario graphique comporte au moins 60 objets supplémentaires à objectif nul pour vérifier la capacité d’affichage : ce n’est pas une mesure de performance ni une validation des recettes de grands ensembles de mods.

![Barre compacte](images/quality/ui-2.2.1-flows.png)

![Direction et bilan](images/quality/ui-2.2.1-direction.png)

![Recherche et filtres](images/quality/ui-2.2.1-browser.png)

## Vérifications

Le comptage ci-dessous correspond aux cas enregistrés dans le banc de tests, et non au nombre d’assertions ni à une mesure de couverture. L’exécution complète comprend **53 cas dans 12 configurations** : générateur 7/2, bibliothèque 18/1, qualité 16/2, solveur 2/1 et vues 10/6. Elle passe. Après les dernières retouches d’affichage, le cas ciblé des choix de flux a également été rejoué avec rendu graphique et passe.

Le cas ciblé vérifie notamment le besoin de cuivre rare sans surplus de fer rare, les directions interdites, la séparation des qualités, les clics et changements de sélection immédiats, les filtres, la conservation des contrôles après échec et la recherche sans recalcul.

Les sauvegardes ont été vérifiées dans des processus isolés, sans ouvrir de sauvegarde personnelle :

- Quatre phases réelles : référence officielle 2.1.18, migration vers 2.2.1, fermeture et réouverture, puis retrait d’une qualité de test.
- Une reprise supplémentaire d’une copie de sauvegarde de développement 2.2.0 vers 2.2.1 : objectifs, qualités, choix de flux et modules du minage conservés.

Les preuves détaillées sont dans `.git/quality-validation/fp-quality-persistence-pmwvhlgt/report.md` et `.git/quality-validation/fp-quality-persistence-h_3n8ueq/report.md`. Les trois tests d’immuabilité des archives passent. L’archive 2.2.1 a aussi été chargée dans un nouveau processus Factorio ; ses fichiers correspondent aux sources et son contrôle ZIP ne détecte pas d’erreur.

## Livraison

Sources sur `feature/quality`, commits `51681f93` et `d9dab557`. L’archive est `.git/quality-validation/artifacts/factoryplanner_2.2.1.zip`, reliée à `/Users/francoisdevemy/Applications/Factorio 2.1/user-data/mods/factoryplanner_2.2.1.zip`.

SHA-256 : `21dd4fc18732b52c30a47a25dafca30753969a7eccbaa53b09bf54990be1d3b0`.

L’ancienne archive 2.2.0 est conservée sans modification. La construction refuse désormais de remplacer une archive existante par un contenu différent. Quitter complètement Factorio puis le relancer permet de charger la nouvelle version sans conserver les informations de l’ancien paquet ouvert.

## Limites

Les choix décrivent les bilans externes du plan principal ; les sous-étages conservent leur contrat proportionnel existant. Ils ne créent pas automatiquement des apports sur chaque flux intérieur d’un sous-étage. La qualité des deux autres solveurs reste différée. Cette livraison termine l’interface demandée ; elle ne vaut pas réception utilisateur de toutes les catégories particulières de production.
