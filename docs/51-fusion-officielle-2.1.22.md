# Fusion de Factory Planner 2.1.22 dans le fork qualité

La version locale **2.2.38** intègre le tag officiel `v2.1.22` (`bc6a878a`) dans le commit de fusion `e87eb8d3`. Le point de départ `41939fd5` est conservé sur `backup/quality-avant-2.1.22-20261115`. [Notes de version officielles](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.22)

- Le cache amont mémorise les résultats des sous-étages pour le calcul classique des plans ordinaires. Modifier un sous-étage invalide son résultat et ceux de ses parents. Les plans qualifiés, spatiaux ou avec objectifs en nombre de machines recalculent tous leurs étages. Le Simplex commun résout toujours les blocs ensemble.
- Navigation au clavier pendant un déplacement, sélection des districts, création d’un plan de consommation depuis un produit de district et export des produits vers un combinateur s’ajoutent aux commandes existantes. Les filtres de combinateur conservent la qualité et respectent le mode Quantité totale.
- La vue compacte masque l’électricité et la chaleur comme dans la version officielle. Elle conserve les grandeurs spatiales et la poussée de la plateforme. Le solveur gaussien signale les résultats qui donneraient un nombre de machines négatif.

## Vérifications

- **Suites natives**. Le passage complet sur Factorio 2.1.24 compte chaque cas une fois par suite et configuration. Les **199 cas sur 38 configurations** passent. Le test du cache vérifie le recalcul d’un sous-étage déplié après une action et la réutilisation du résultat du bloc voisin.
- **Plans exportés**. Neuf exports et deux variantes, sous deux profils de recherche, avec trois imports par combinaison. Les sept exports déjà valides et les deux variantes atteignent leurs objectifs. Leurs entrées et débits de lignes correspondent à la référence 2.1.21 à 10⁻⁶ relatif ou 10⁻⁸ absolu. Les deux exports déjà invalides ont gardé leur statut.
- **Sauvegardes**. Migration depuis les versions officielle 2.1.19 et locale 2.2.37, réouverture sur un autre processus et retrait d’une qualité de test. La sauvegarde de la fabrique rare a été chargée avec les mods locaux dans trois processus isolés, trois recalculs par processus. Les objectifs et étages passent les contrôles, et le SHA-256 de la sauvegarde source est identique.
- **Archive et interface**. Les contrôles de blocs et de Space Age passent sur le ZIP en français et en anglais. Les captures natives vérifient les vues du bloc, du plan, de la conversion et des recettes qualifiées. Le validateur de traduction vérifie les clés françaises, les balises et les paramètres.

## Installation locale

L’archive est installée par lien symbolique dans le dossier des mods Factorio 2.1. Un lancement isolé avec les liens installés pour 2.2.37 et 2.2.38 a chargé la 2.2.38.

- Archive `.git/quality-validation/artifacts/factoryplanner_2.2.38.zip`
- SHA-256 `3995ac3b27daeb292147f6f178ff51979be23c666f91dfb1f929ba3446d67e6b`
- Journaux et captures `.git/quality-validation/integration-2.1.22/`

Quitter complètement Factorio puis le relancer pour charger la nouvelle version dans la session de jeu.
