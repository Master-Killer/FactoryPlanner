# Sélecteur de technologies — 2.2.14

**13 octobre 2026.** L’option A du [plan accepté](25-selecteur-technologies-plan.md) est implémentée : choix natif d’une technologie et panneau compact présentant ses packs, quantités, durée par unité, cout total, niveau courant et état de recherche. Les objectifs de même durée restent distincts.

## Méthode et résultats

Les contrôles exécutent le mod avec les prototypes réels de **Factorio 2.1.21**, dans des instances isolées. Les tests du dépôt sont comptés par couple cas/configuration, sans additionner les relances ni les lignes de journal répétées. La campagne complète comprend **65 contrôles dans 13 configurations**, répartis entre les suites dimensions, génération, bibliothèque, qualité, solveurs et vues.

La comparaison du catalogue parcourt exhaustivement les technologies visibles à unités de science du jeu chargé. Le cache pYanodon complet est décodé avec le décodeur de sa copie locale, puis importé comme technologies de test ; les packs absents sont représentés par des objets de test. Les entrées du cache sans cout unitaire complet ne sont pas inventées. Le nombre total d’unités manquant reçoit une valeur de test, sans être présenté comme cout réel.

| Vérification | Résultat |
|---|---|
| Suites du dépôt | Tous les contrôles passent ; séparation des technologies, capacités et qualité de science incluses. |
| Cas technologique sous Space Age | Robotique logistique utilise exactement rouge, vert, bleu et blanc. Ajout, édition, conversion par le dialogue et calcul dans les trois solveurs ordinaires passent. |
| Catalogue avec le corpus pYanodon | **1 145 technologies distinctes** vérifiées, dont **956 importées du cache complet** : durée, quantités normalisées, produit distinct et métadonnée technologique. Chaque technologie est comptée une fois. |
| Sauvegardes réelles | Sauvegarde de référence 2.1.18, migration et conversion explicite, rechargement dans un processus neuf, puis retrait d’une qualité de test : toutes les phases passent. Commentaire et module du laboratoire sont conservés. |
| Rendu graphique | Bouton natif et panneau inspectés sur une capture réelle Space Age. Le dialogue montre une technologie précise et les quantités de chacun de ses packs. |
| Syntaxe et contenu | Fichiers Lua modifiés vérifiés avec `luac -p` ; différences Git contrôlées ; archive construite par le contrat `tests/validation/package.py`. |

Aucun chiffre de vitesse ou de mémoire n’est déduit de ces vérifications. Le corpus pYanodon contrôle la représentation des couts ; il ne simule pas une partie pYanodon entière. Les archives complètes disponibles localement exigent Factorio 2.0 et ont été refusées par Factorio 2.1 : leurs composants de jeu n’ont pas été validés sous 2.1.

## Utilisation

Dans l’ajout d’un objectif, choisir **Technologies**, puis cliquer sur l’icône du sélecteur natif. Le débit s’exprime en unités de recherche selon la période choisie dans Factory Planner ; la définition par nombre de laboratoires reste disponible. Ajouter ensuite la ligne depuis l’objectif, comme pour les autres produits.

La durée affichée est celle d’une unité à vitesse 1, pas celle de la recherche entière. Les ratios des packs sont les valeurs brutes de la technologie ; les ingrédients calculés tiennent séparément compte des capacités de science, de la qualité, de la consommation du laboratoire et de la productivité.

Les prérequis manquants et technologies déjà recherchées restent planifiables. Une recherche par déclencheur ou sans laboratoire exploitable affiche un diagnostic et ne peut pas être soumise comme objectif de laboratoire. La qualité des packs reste configurée sur la ligne ; celle du laboratoire reste indépendante.

![Robotique logistique et ses packs rouge, vert, bleu et blanc](images/quality/ui-2.2.14-technology-selector.png)

## Anciens plans

Les objectifs par durée ne sont pas automatiquement attribués à une technologie. Dans une usine invalide contenant ces références, **Choisir une technologie** ouvre leur conversion explicite. Les anciennes lignes associées sont remplacées ensemble lorsque leur relation avec le produit est connue ; les références ambiguës d’un ancien import restent à choisir séparément.

Le choix conserve le débit prérempli, les commentaires, les modules, les diffuseurs et les laboratoires encore compatibles. Un laboratoire incompatible est remplacé via les règles de défaut du projet, avec un message. Les contraintes de flux et les objets libres des sous-étages sont redirigés vers le nouvel objectif. La réparation générique ne supprime pas silencieusement une recherche en attente de conversion.

Le nom d’une technologie disparue demeure une référence à traiter. La génération relit les couts du modset final lors d’un changement de configuration. Les états du panneau sont propres à la force du joueur et se rafraichissent notamment après une recherche et un changement de force.

La conversion utilise la validation existante et des noms stables ; aucune nouvelle représentation persistante parallèle des couts n’a été ajoutée.

## Limites conservées

Le mode « terminer en N minutes », le niveau futur arbitraire et le suivi de progression restante restent l’extension séparée prévue dans le plan. Les flux qualifiés restent pris en charge par Simplex, avec le diagnostic existant pour les autres moteurs. Le parcours complet de la fenêtre native au clavier et une partie pYanodon compatible 2.1 restent à vérifier manuellement.

## Reproduire les vérifications

Définir `FACTORIO` vers l’exécutable installé, puis :

```sh
bash tests/run.sh suites
FP_TEST_SPACE_AGE=1 bash tests/run.sh suite quality normal Technology
FP_TEST_GRAPHICS=1 FACTORIO_GUI_LAUNCH=1 FP_TEST_SPACE_AGE=1 \
  bash tests/run.sh suite quality normal Technology
python3 -B tests/validation/persistence.py
```

Le validateur `tests/validation/technology-catalog.py` accepte soit `--mods` pour des archives pYanodon compatibles déjà présentes, soit `--cost-cache` pour un corpus. Pour un cache compressé, fournir aussi `--cache-decoder` vers le fichier `pypostprocessing/lib/lempel-ziv-welch.lua` correspondant. Ces fichiers externes sont lus ou copiés temporairement, sans modifier les installations de référence.

Le corpus complet examiné provient de `pyalternativeenergy/cached-configs/pyalienlife+pyalternativeenergy+pycoalprocessing+pyfusionenergy+pyhightech+pyindustry+pypetroleumhandling+pyrawores.lua`, copie locale au commit `9ce83411e882322bd4559f8ec8b9e243c5bca1b2`. Journaux détaillés et sauvegardes de vérification restent dans `.git/quality-validation` et l’instance de test du dépôt.
