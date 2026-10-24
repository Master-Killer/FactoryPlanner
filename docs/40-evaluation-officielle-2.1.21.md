# Évaluation de Factory Planner 2.1.21 et intégration au fork qualité

Évaluation du **25 octobre 2026**. Référence locale : `feature/quality`, `553521cb`, version livrée `2.2.29`. Référence officielle déjà intégrée : `v2.1.19`, `537e3823`. Nouvelle cible : **`v2.1.21`, `ca6e3f15`**, comprenant la refonte de `2.1.20`.

**Méthode et portée.** Comparaison des modifications officielles et analyse ciblée du calcul, des modèles, des migrations et des interactions avec nos modifications ; simulation de fusion dans un clone temporaire ; neuf scénarios synthétiques construits avec les vrais objets Factory/Line/Machine, exécutés avec les trois solveurs sur quatre révisions, soit **108 observations distinctes** ; trois imports neufs du même plan réel de 43 recettes par version comparée ; cinq configurations des suites officielles, soit **35 cas**. Exécution dans **Factorio 2.1.23**, build 87750, mac-arm64, avec `--disable-audio`, répertoires utilisateur et mods isolés. Les relances de contrôle ne sont pas additionnées à ces effectifs. Ces sondes couvrent des comportements choisis, pas un échantillon statistique des sauvegardes des joueurs. Aucune mesure de performance.

> **Complément sur les chaines réelles :** le [rapport de vérification des exports](41-verification-chaines-officielle-2.1.21.md) précise les termes et remplace la recommandation générique de compatibilité formulée ici. Les deux nouveaux exports conservent leurs résultats ; un ancien plan change son approvisionnement en accumulateurs.

## Avis

**La mise à jour est intéressante à intégrer, mais une fusion qui reprend toutes les nouvelles règles de calcul modifierait certaines chaines existantes.** Deux changements de comportement sont reproduits dans le jeu : importation supplémentaire après épuisement d’un surplus avec le séquentiel, et importation plus permissive des intermédiaires avec Simplex.

La suppression de la catégorie « sous-produits » **ne supprime pas leur production, leur réemploi ni leur présence dans le bilan**. Elle rassemble les sorties dans `products`, les entrées dans `ingredients`, puis distingue la part demandée et le reste avec `target_amount` et `required_amount`. Cette représentation convient à nos sorties de plusieurs qualités si toutes les allocations continuent à utiliser l’identité complète objet + qualité + température.

**Recommandation : adopter le nouveau modèle commun et les entrées imposées, en conservant nos contraintes de flux et les résultats antérieurs des plans sans objectif d’entrée.** Ne pas maintenir deux représentations persistantes des sous-produits. La compatibilité des règles de calcul peut se déduire des objectifs existants, sans ajouter un nouveau réglage à l’utilisateur.

## Ce qu’apporte l’officielle

La [2.1.20](https://mods.factorio.com/mod/factoryplanner/changelog) ajoute les objectifs de consommation, l’activation des objectifs, la sélection rapide des districts et usines, le surlignage d’objets identiques, des raccourcis de sélection, et des restrictions de surface plus complètes pour les recettes virtuelles. Elle remplace aussi les dimensions absolues des fenêtres par des pourcentages et retire la préférence de satisfaction des ingrédients.

La **2.1.21** corrige ensuite le chargement quand un objet précédemment enregistré a disparu des prototypes : `can_define_factory_item` vérifie désormais l’existence du prototype avant d’appeler `has_flag`. C’est cette version corrigée qu’il faut cibler.

Deux commits doivent être distingués :

| Commit | Changement | Effet constaté |
| --- | --- | --- |
| `233d551c`, suppression des sous-produits, #926 | Unifie les sorties et remplace les anciens indicateurs d’affichage | Le séquentiel conserve encore la protection contre les surplus épuisés sous le nom `known_surplus` |
| `63d4bbc4`, objectifs d’entrée, #919 | Branche les consommations ciblées dans les moteurs ; retire `known_surplus` ; autorise l’import de tous les intermédiaires avec Simplex | Les deux changements de calcul décrits ci-dessous apparaissent dans cette évolution |

La distinction répond directement à la question : **le changement de présentation est dissociable des ruptures de calcul**. L’[intention de conception officielle](https://github.com/ClaudeMetz/FactoryPlanner/issues/843) était bien d’unifier entrées et sorties tout en gardant l’information sur les productions incidentes.

## Chaines susceptibles de changer

### 1. Séquentiel : un surplus épuisé peut être remplacé par une importation

Cas synthétique, sans objectif de consommation :

- Source : `1 minerai → 1 P + 10 A + 10 B`, dimensionnée pour produire **1 P/s**.
- Premier consommateur : `10 A → 1 C` ; il utilise tous les A disponibles.
- Second consommateur : `1 A + 1 B → 1 D` ; aucun D n’est demandé comme objectif.

| Résultat | Officielle 2.1.19 | Après #926 seul | Officielle 2.1.21 | Notre branche actuelle |
| --- | ---: | ---: | ---: | ---: |
| Production de P, /s | 1 | 1 | 1 | 1 |
| Fabrications du premier consommateur, /s | 1 | 1 | 1 | 1 |
| Fabrications du second consommateur, /s | 0 | 0 | **10** | 0 |
| Import supplémentaire de A, /s | 0 | 0 | **10** | 0 |
| Erreur du solveur | Aucune | Aucune | Aucune | Aucune |

La nouvelle boucle de `determine_consuming_ratio` ignore les ingrédients sans surplus disponible. B suffit donc à dimensionner le second consommateur ; son besoin de A devient une entrée externe. L’ancienne mémoire des surplus déjà épuisés bloquait cette consommation.

**Conséquence pratique :** une chaine de valorisation de surplus peut demander davantage d’approvisionnement, de machines et d’énergie après mise à jour, sans avertissement. Ce n’est pas une perte de matière dans le bilan : c’est une modification de la règle qui décidait si la recette devait fonctionner.

La variante qui donne explicitement priorité à A épuisé maintient le second consommateur à zéro en 2.1.21. Inverser l’ordre des consommateurs évite également cette importation dans ce cas précis, mais change l’allocation des surplus. Ce sont des adaptations locales, pas une garantie générale de compatibilité.

### 2. Simplex : une production interne bloquée peut être remplacée par des achats d’intermédiaires

Autre scénario : objectif **1 D/s**, recette `A + B → D`, puis une recette interne qui produit A et B mais dont le nombre de machines est imposé à zéro.

| Résultat Simplex | 2.1.19 | 2.1.21 | Notre branche |
| --- | ---: | ---: | ---: |
| Objectif D réalisé, /s | 0 | **1** | 0 |
| Import de A, /s | 0 | **1** | 0 |
| Import de B, /s | 0 | **1** | 0 |

La version précédente limitait les importations d’intermédiaires selon leur présence dans l’ordre des lignes, via `cycled_intermediates`. La nouvelle les autorise pour tous les intermédiaires, avec une pénalité dans l’objectif. Cette évolution améliore la faisabilité et retire une dépendance à l’ordre, mais **une pénalité n’interdit pas une importation**.

Pour notre fork, les politiques `balance`, `free`, `input` et `output` doivent rester prioritaires. Copier le moteur officiel en écrasant ces règles permettrait notamment d’importer des objets qualifiés que notre plan est censé produire lui-même.

### 3. Ce qui reste fonctionnel dans les observations

Les scénarios ordinaires sans surplus partagé, le réemploi d’un seul coproduit et les consommations de surplus disjoints conservent leurs résultats. Les observations Gaussiennes ne montrent pas de nouvelle différence sur ces scénarios. Un cas déjà signalé `free_items_unbalanced` le reste sur les quatre révisions ; il n’est pas attribué à la mise à jour.

Le plan réel documenté dans [la reproduction du Simplex officiel](reproductions/simplex-officiel-sans-qualite/README.md), avec raffinage, recyclage et objectif d’un four en acier normal par seconde, donne :

| Version | Imports neufs satisfaisant l’objectif | Résultat |
| --- | ---: | --- |
| Officielle 2.1.19 | 0 / 3 | `in_progress`, objectif réalisé nul |
| Officielle 2.1.21 | **3 / 3** | 1 four/s, sans erreur |
| Notre branche | **3 / 3** | 1 four/s, sans erreur |

Sur ce plan, 2.1.21 et notre branche calculent aussi les mêmes besoins externes : **5 070 175 W**, **1,6 huile lourde/s**, **1,2 eau/s**, **1,2 wagon/s**. Cela ne prouve pas une correction générale de la stabilité numérique : les changements d’importation modifient la matrice, alors que les changements officiels de `LUDecomposition.lua` et `SimplexTableau.lua` portent ici principalement sur la localisation des constantes. Nos correctifs numériques doivent être conservés jusqu’à validation spécifique de leur remplacement.

## Comment l’intégrer à nos changements

### Trois approches possibles

| Approche | Avantage | Risque / limite |
| --- | --- | --- |
| Fusion complète avec les nouvelles règles officielles | Suit au plus près le comportement amont | Accepte les changements silencieux de calcul reproduits ci-dessus |
| **Modèle officiel, adaptation de compatibilité ciblée — recommandée** | Apporte les objectifs d’entrée et évite deux modèles de données persistants | Nécessite de conserver les règles de surplus des anciens plans et nos contraintes de flux |
| Reprise de correctifs isolés uniquement | Faible impact immédiat | Retarde les objectifs d’entrée et laisse diverger les interfaces |

La simulation réelle de fusion entre `553521cb` et `ca6e3f15`, avec base commune `537e3823`, produit **27 chemins en conflit**, dédupliqués par `git diff --name-only --diff-filter=U`. Elle a lieu exclusivement dans `/tmp/fp-update-audit-20261025`. [Liste complète](verification/mise-a-jour-2.1.21/conflits.txt). Le nombre de conflits ne mesure pas à lui seul l’effort : plusieurs risques importants concernent des fichiers que Git fusionne automatiquement.

| Domaine | Adaptation nécessaire |
| --- | --- |
| Modèles `Factory`, `FactoryItem`, `SimpleItem`, `Floor`, `Line` | Adopter les catégories d’objectifs et les allocations amont ; garder les qualités, quantités totales, réglages et sérialisation du fork |
| `solver.lua` | Calculer les objectifs d’entrée et de sortie avec qualité ; conserver les coefficients qualité, carburants, sous-étages et recettes virtuelles ; adapter l’allocation amont avec des clés complètes |
| Séquentiel | Garder la protection contre l’épuisement pour les anciens plans sans objectif d’entrée ; vérifier séparément la règle retenue pour les nouveaux plans alimentés par une entrée ciblée |
| Simplex et factorisation | Ajouter les objectifs d’entrée sans remplacer nos autorisations d’import/export, la récupération des sorties libres et les correctifs numériques |
| Catalogue et sélecteurs | Adapter le filtrage amont des productions/consommations nettes à la qualité ; ne pas éliminer une recette qui transforme une qualité en une autre simplement parce que le nom de l’objet reste identique |
| Vue principale et compacte | Reprendre la distinction objectif/reste ; conserver les badges de qualité, contrôles des flux, vue des quantités totales et raccourci des technologies |
| Districts | Agréger `top_floor.products` une seule fois ; maintenir l’exclusion des plans en quantités totales et nos noms de districts automatiques |
| Génération et disponibilité | Reprendre les restrictions de surface en préservant minage qualifié, recherche et collecte d’astéroïdes ; vérifier la disponibilité de ces recettes après changement de district |
| Dimensions et traductions | Convertir nos préférences de taille sans perdre le mode pleine hauteur ; adapter toutes les nouvelles clés françaises et vérifier les paquets finaux |

**Point de migration bloquant pour une intégration naïve :** la migration officielle `2.1.20` est numériquement antérieure à notre version `2.2.29`. L’ajouter sous son numéro officiel ne la fait pas exécuter sur nos sauvegardes : `determine_migrations` compare les versions. Les exports changent de `products` vers `items` et chaque objectif reçoit `category` et `active`.

Il faut donc une adaptation de migration dans la prochaine version du fork, par exemple `2.2.30`, avec détection de structure pour ne pas retraiter les données officielles déjà migrées. Couvrir à la fois les objets en sauvegarde et les exports `2.2.x`, en conservant qualités, contraintes de flux, quantités totales et recettes d’astéroïdes. Ne pas remplacer directement notre installation par l’archive officielle : ce serait aussi un retour à un numéro de version inférieur et à un modèle sans nos fonctionnalités.

Les nouveaux objectifs d’entrée représentent une **consommation à atteindre**, pas un plafond absolu d’approvisionnement. Dans Simplex, la variable `input` ciblée coexiste avec des variables d’importation libres pénalisées ; le test officiel vérifie aussi qu’un objectif de machines peut dépasser une consommation ciblée. L’interface devra conserver cette distinction avec nos interdictions de flux.

### Ordre de travail proposé

1. Enregistrer les résultats de plans de référence et leurs exports avant modification ; travailler sur une branche d’intégration dédiée.
2. Intégrer modèles, migrations et clés qualité, puis les trois moteurs en conservant les règles de compatibilité et les contraintes explicites.
3. Adapter sélecteurs, allocations, districts et deux vues ; vérifier les rendus réels avant de figer l’interface.
4. Tester les sauvegardes et exports officiels et `2.2.x`, puis les paquets français et anglais. Livrer seulement après comparaison des résultats des anciens plans.

Critères de validation : aucune nouvelle importation sur les anciens plans de référence sans décision explicite ; bilan matière par qualité et température ; épuisement d’un surplus partagé ; priorités ; consommateurs multiples ; carburants ; sous-étages ; cycles de recyclage ; restriction `balance` ; objectifs d’entrée en débit et en machines ; quantités totales ; recherche ; collecte d’astéroïdes ; ouverture après migration et réimport d’un export.

## Validation et limites

Les suites officielles **solver**, **lib** et **generator** passent : **35 cas, zéro échec, cinq configurations**. Elles comprennent les nouveaux objectifs d’entrée, catégories d’objectifs, allocations, sélecteurs et règles d’éligibilité des recettes. Le premier lancement de la configuration `item-recipes` avait omis le mod officiel `recycler`, que le lanceur amont active ; après alignement exact de ce jeu de mods, cette configuration et les autres passent. Ce défaut de préparation n’est pas un beugue officiel.

Les probes synthétiques utilisent base seule ; le plan réel utilise Space Age et ses dépendances officielles. Les sources du mod évaluées restent inchangées. Les résultats complets et la méthode de relance sont dans le [dossier de vérification](verification/mise-a-jour-2.1.21/README.md), avec les [observations comparées](verification/mise-a-jour-2.1.21/observations.md).

**Non vérifié à ce stade :** migration effective d’une sauvegarde personnelle vers un fork fusionné, ensemble des chaines de nos sauvegardes, comportement complet avec pY, rendu visuel de la nouvelle interface et nouvelle livraison. Aucune fusion n’a été appliquée à notre branche, aucune installation ni sauvegarde personnelle n’a été modifiée. Le travail livré ici est l’évaluation et son matériel de reproduction.
