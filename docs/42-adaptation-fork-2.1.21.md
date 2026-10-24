# Adaptation du fork à Factory Planner 2.1.21

La version locale **2.2.30** adopte le modèle officiel 2.1.21 et conserve les qualités, les contraintes explicites de flux, les quantités totales, le choix des technologies et la collecte d’astéroïdes. L’intégration est enregistrée sur `codex/adaptation-fp-2.1.21`, avec une branche de sauvegarde `backup/quality-avant-2.1.21-20261025`.

## Comportement obtenu

Les objectifs peuvent porter sur une production ou une consommation, être désactivés, et conserver leur qualité exacte. Les produits contiennent leur quantité totale ; leur part affectée à l’objectif et leur excédent servent à construire les deux affichages correspondants. Le stockage, les copies, les exports, les quartiers et la vue compacte utilisent ce modèle commun.

Le Simplex autorise désormais les apports extérieurs d’intermédiaires selon les règles officielles. Les contraintes du fork restent applicables par objet et qualité : équilibre sans échange, entrée seule, sortie seule ou échange libre. Un objectif de consommation ne contourne pas une interdiction explicite d’entrée. Il n’y a pas de mode général reproduisant les anciens calculs.

Le séquentiel reprend les évolutions officielles 2.1.21, avec les protections existantes contre les coefficients nuls. Les plans comportant des qualités continuent à nécessiter le Simplex à tous les étages. Le sélecteur de recettes conserve le recyclage d’un objet vers une qualité supérieure, même lorsque cette recette consomme davantage de cet objet qu’elle n’en produit.

Les sauvegardes de développement et les anciens exports sont migrés. Les nouveaux exports utilisent le format de qualité 3, afin qu’un ancien fork ne les accepte pas en perdant les catégories d’objectifs. Les réglages explicites de qualité et de flux ne sont pas réinitialisés.

## Vérification des chaines fournies

Méthode : **neuf exports distincts**, deux variantes de diagnostic, deux profils de recherche et trois imports neufs par cas et profil. Les répétitions sont identiques et ne sont pas additionnées au nombre de plans. La comparaison porte sur les entrées externes et chaque ligne, avec des tolérances relative de 10⁻⁶ et absolue de 10⁻⁸. Les lieux sont Fulgora pour les plans électromagnétiques et Vulcanus pour le plan de tungstène.

Les **sept plans valides atteignent leurs objectifs**. Leurs entrées et leurs débits de lignes correspondent à la simulation amont précédente. Les deux anciens exports contenant des références de recherche obsolètes restent invalides, comme avant ; ils ne constituent pas une régression de cette intégration.

Le changement d’approvisionnement du plan électromagnétique est confirmé : **0,159137 accumulateur/s** peut être fourni de l’extérieur, à la place de **0,530457 batterie/s**, tout en atteignant la même production scientifique. La contrainte existante **« Contraint » sur les accumulateurs** impose leur fabrication sur place et retrouve le fonctionnement précédent sur ce plan. C’est une décision explicite d’approvisionnement, pas une règle de compatibilité appliquée à tous les plans.

Voir le [tableau des résultats](verification/integration-2.1.21/chaines.md). Le lanceur reproductible est [upstream-update.py](../tests/validation/upstream-update.py) ; il exige `FACTORIO` et un nouveau dossier de sortie.

## Validation native et sauvegardes

Méthode : **88 cas distincts dans 15 configurations**, dédupliqués par suite, configuration et nom de test. Les relances, les langues supplémentaires et les essais de sauvegarde ne sont pas ajoutés à ces nombres. Factorio **2.1.23**, instances séparées, lancements avec `--disable-audio`.

- Les 88 cas passent : solveurs, modèles, copies, objectifs, interfaces, qualités, cas numériques et Space Age. [Détail par configuration](verification/integration-2.1.21/suites.md).
- L’archive finale passe les 22 cas de la configuration qualité normale en français et en anglais. Les fichiers français sont contrôlés exhaustivement : paramètres, balises et unicité des clés.
- Quatre processus vérifient de vraies sauvegardes : référence officielle 2.1.19, migration avec création de plans qualifiés, réouverture, puis retrait d’une qualité de test. Chaque phase écrit une sauvegarde contrôlée. [Journaux](verification/integration-2.1.21/persistance).
- La sauvegarde fournie est chargée dans trois processus, avec trois recalculs chacun. Tous passent les vérifications des objectifs et des étages. L’original reste identique : SHA-256 `cc9def814e5137a754ee20e2f67d88fe1388ff405ff5db339633d4d9123e7252`. [Journaux](verification/integration-2.1.21/sauvegarde).
- Les vues principale, compacte et le sélecteur français ont été inspectés sur des captures du rendu natif. Les captures sont conservées localement dans `.git/quality-validation/integration-2.1.21-2.2.30/`. [Journal graphique](verification/integration-2.1.21/interface.log).

Ces validations couvrent les scénarios décrits ; elles ne garantissent pas toutes les combinaisons possibles de mods ou de recettes.

## Livraison locale

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.30.zip`.

SHA-256 : `1ff8036b457986f9f6c02c7a4e9b2abf85af76d2a8a3e02538a8faa4837f5389`.

L’intégrité, l’absence de doublons, la version et la correspondance du contenu du mod avec les sources sont vérifiées. Le lien versionné est installé dans `/Users/francoisdevemy/Applications/Factorio 2.1/user-data/mods/`, et `factoryplanner` reste activé. Les anciennes archives et leurs liens sont conservés. Aucune publication distante n’a été effectuée.

**Quitter complètement puis relancer Factorio** pour charger cette version. Une instance déjà ouverte peut conserver l’ancienne archive.
