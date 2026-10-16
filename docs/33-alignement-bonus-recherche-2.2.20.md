# Alignement des bonus de recherche — 2.2.20

La ligne **Lab Research Speed** adopte le même retrait et la même taille d’icône que les bonus de productivité. Son icône associe le laboratoire au symbole de vitesse. Le bonus courant utilise désormais un signe explicite : `+0%`, comme les lignes précédentes. Une fine séparation distingue la vitesse des quatre bonus de productivité, en conservant les colonnes Current et Custom.

Les valeurs personnalisées et le calcul des laboratoires conservent leur fonctionnement. La correction reste limitée aux sprites et à la construction du tableau des Utilitaires ; le scénario graphique rend également visibles les lignes Steel plate et Plastic bar pour reproduire la composition de la capture utilisateur.

## Vérification

Le rendu final est contrôlé dans une instance isolée de Factorio 2.1.22 avec Space Age : icônes, alignement des libellés, séparation et pourcentage signé. Le test de technologie continue de vérifier la saisie et le recalcul du bonus personnalisé.

Les six suites existantes passent. Méthode de comptage : chaque couple cas/configuration du lancement complet est compté une fois, sans additionner les exécutions graphiques ciblées, soit **69 vérifications dans 13 configurations**. Le dernier ajustement du sprite et du scénario de capture est ensuite contrôlé par le lancement graphique ciblé. Syntaxe Lua et différences vérifiées.

![Tableau corrigé](images/quality/ui-2.2.20-laboratory-speed.png)

## Livraison

Archive générée par `tests/validation/package.py` : `factoryplanner_2.2.20.zip`. Le lien versionné est ajouté au dossier des mods Factorio 2.1, en conservant les précédents. Quitter complètement puis relancer Factorio pour charger la correction.

SHA-256 : `9901184fee14c17b0f8dd4124361f099071d3658655ae6b3950c0a52310c3def`.
