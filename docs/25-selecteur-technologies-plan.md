# Sélecteur de technologies : analyse et plan d’implémentation

**13 octobre 2026 — proposition de conception, sans modification du fonctionnement du mod.**

Remplacer les objectifs « Recherche 5 s / 30 s / 60 s » par le choix d’une **technologie réelle**. Chaque technologie doit conserver son nom, son icône, ses ingrédients et quantités exacts, son temps par unité et son cout total. Les laboratoires compatibles sont ensuite déterminés à partir de ses ingrédients.

La solution proposée réutilise les lignes, objectifs et solveurs de Factory Planner. Elle change l’identité des recherches et leur sélection, sans créer un second moteur de calcul.

## Méthode et portée des vérifications

L’analyse porte sur le générateur, les objectifs, les lignes, les disponibilités, la traduction, les coefficients de recherche, les migrations et les dialogues du checkout `FactoryPlanner-quality`, branche `feature/quality`. La version locale examinée est **2.2.12**, au commit `7acf571c` pour la fin de l’analyse.

Les contrats d’API ont été vérifiés dans les **JSON officiels fournis avec l’installation Factorio 2.1.21**, puis confrontés aux pages officielles en ligne. Les exemples de technologies proviennent des sources installées de base et Space Age, ainsi que des copies locales de pYanodon. Ces exemples servent à vérifier des cas précis ; ils ne constituent pas un inventaire statistique de toutes les technologies ni de la partie personnelle.

**Vérification native ciblée : un cas de test, dans une configuration isolée.** `testResearchPrototypes`, configuration `generator/normal`, a réussi sous Factorio 2.1.21. Ce test confirme le regroupement actuel, dont l’union de packs décrite ci-dessous ; il ne valide pas le futur sélecteur. Aucune interface nouvelle ni campagne complète pYanodon n’a été exécutée.

Commande utilisée :

```sh
FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio' \
  bash tests/run.sh suite generator normal Research
```

Le premier lancement a été bloqué par la restriction d’écriture du bac à sable sur la configuration de test dans `.git/factorio-instances`. La relance autorisée a terminé avec succès. Le test utilise une instance isolée, sans charger les sauvegardes personnelles.

## Pourquoi l’affichage actuel ne correspond pas aux technologies

| Constat vérifié | Conséquence |
|---|---|
| `research_cost()` utilise la durée et les quantités différentes de 1 pour construire sa clé. Les noms des packs consommés à raison de 1 ne participent pas à cette clé. | Deux technologies de même durée, mais de packs différents, peuvent être regroupées. |
| Le générateur accumule les ingrédients de toutes les technologies d’un groupe accepté par un laboratoire. | Il peut produire une union de packs qui ne décrit aucune technologie du groupe. |
| Une recherche est reproduite dans les ensembles d’entrées de laboratoires qui l’acceptent. | Le catalogue dépend des laboratoires plutôt que des technologies recherchées. |
| Le produit est nommé `custom-research-<ticks>`. | Toutes les recherches de même durée produisent le même objectif ; changer uniquement leur nom ou icône ne suffirait pas à les séparer dans le calcul. |
| L’icône de la recette représente un laboratoire ; celle du produit représente une fiole avec une durée. | Le joueur ne peut pas reconnaitre la technologie qu’il dimensionne. |

**Exemple reproduit par le test existant :** une technologie utilise les packs 1+2 pendant 23 s ; une autre utilise 1+3 pendant 23 s. Pour un laboratoire acceptant les trois packs, le test attend explicitement une recette consommant **1+2+3**. Cette attente devra être remplacée par la séparation des deux technologies.

Sources dans le projet : [clé des couts](../modfiles/backend/handlers/generator_util.lua), fonction `research_cost()` ; [construction des recherches](../modfiles/backend/handlers/generator.lua), blocs à partir des lignes 542 et 810 ; [test de l’union](../tests/suites/generator/research.lua), lignes 226–229.

Les quantités supérieures à 1 ne sont pas totalement ignorées aujourd’hui : elles peuvent séparer des groupes. Cela ne résout ni les collisions entre ensembles de packs à quantité 1, ni la perte de l’identité technologique dans le produit de sortie.

## Données réelles disponibles

### Une technologie définit son propre cout

`research_unit_ingredients` fournit les noms des packs et leur quantité **par unité de recherche**. `research_unit_energy` fournit la durée runtime utilisée par le calcul existant, convertie en secondes par division par 60. Le prototype `TechnologyUnit.time` exprime directement des secondes ; le test natif vérifie cette conversion sur une technologie de 17 s. Le cout total provient de `research_unit_count`, ou d’une formule de niveau définie par `count_formula`. [ResearchIngredient](https://lua-api.factorio.com/latest/concepts/ResearchIngredient.html), [TechnologyUnit](https://lua-api.factorio.com/latest/types/TechnologyUnit.html), [LuaTechnologyPrototype](https://lua-api.factorio.com/latest/classes/LuaTechnologyPrototype.html).

La combinaison **rouge / vert / bleu / blanc** est bien concrète : Space Age remplace les ingrédients de `logistic-system` par ces quatre packs, tous à quantité 1. Voir le fichier installé [base-data-updates.lua](</Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/data/space-age/base-data-updates.lua:403>). Elle doit apparaitre par la sélection de **Robotique logistique**, avec ses données finales, sans ajouter manuellement une combinaison de couleurs.

Le cache pYanodon de la configuration `pycoalprocessing` contient notamment `physical-projectile-damage-3` avec 3 rouges, 2 verts et 1 militaire, à 90 s par unité. D’autres niveaux emploient des ratios plus élevés et d’autres durées. Il s’agit d’un exemple de cette configuration précise, pas d’une affirmation sur les couts finaux de toute installation pYanodon. [Source publique du cache](https://raw.githubusercontent.com/pyanodon/pycoalprocessing/master/cached-configs/pycoalprocessing.lua), [copie locale examinée](../../pycoalprocessing/cached-configs/pycoalprocessing.lua), commit `1c998789e3bcb507ed512af86edfd44b7361011d`.

La génération doit donc lire **les prototypes runtime finaux du modset chargé**. Lire seulement les définitions initiales de `data.raw`, coder une liste de packs vanilla ou figer les caches pYanodon serait insuffisant. Les modifications de données des mods sont exécutées avant le runtime. [Cycle de vie officiel](https://lua-api.factorio.com/latest/auxiliary/data-lifecycle.html).

### Catalogue commun et état de la force

Les ingrédients, l’icône et les caractéristiques du prototype servent à générer les objets de calcul. Le niveau courant, l’état recherché, les prérequis, le cout courant et la progression se lisent dans `player.force.technologies[name]`. Le catalogue partagé ne doit pas enregistrer l’état d’un joueur comme état universel.

`LuaTechnology.research_unit_count` inclut déjà le multiplicateur de cout de recherche, sauf exception déclarée par le prototype. Il faut donc éviter de le multiplier une seconde fois. Les formules utilisent `L` ou `l` ; Factorio fournit `helpers.evaluate_expression()` pour les évaluer. [LuaTechnology](https://lua-api.factorio.com/latest/classes/LuaTechnology.html), [évaluation des expressions](https://lua-api.factorio.com/latest/classes/LuaHelpers.html#evaluate_expression).

Pour un laboratoire, tous les packs de la technologie doivent appartenir à `lab_inputs`. Les entrées supplémentaires du laboratoire ne deviennent jamais des ingrédients de la recherche. Vitesse, productivité, consommation de science et qualité restent des paramètres distincts. [LuaEntityPrototype](https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html#lab_inputs), [LuaForce](https://lua-api.factorio.com/latest/classes/LuaForce.html#laboratory_productivity_bonus).

Le projet local `sw-rates` utilise déjà une configuration de laboratoire identifiée par `technology.name`, avec icône technologique et compatibilité fondée sur les ingrédients. C’est un précédent utile pour le modèle, pas un calcul à recopier : sa copie examinée contient encore un TODO sur la consommation de science liée à la qualité. Référence locale : [lab.lua](../../sw-rates/sw-rates-lib/configurations/lab.lua), commit `92cf6464a8ac9fecf40450d5f1f8eb61c1355e75`.

## Choix d’interface

| Proposition | Intérêt | Limite / décision |
|---|---|---|
| **A. Sélecteur natif de technologies et panneau de détails compact** | Factorio accepte `choose-elem-button` avec `elem_type="technology"`. Réutilise une interaction du jeu et évite une seconde grande grille d’objets dans Factory Planner. | **Option recommandée pour commencer.** Vérifier visuellement la recherche, les filtres et la navigation sur le modset pYanodon avant de développer le dialogue complet. |
| **B. Liste dédiée : icône, nom, packs × quantités, durée, état** | Permet des filtres explicites par pack, laboratoire et état ; les ratios se comparent sans survol. | Retenir cette option si le sélecteur natif ne permet pas une sélection confortable. Une liste bornée ou paginée évite de construire tout l’arbre à chaque ouverture. |
| **C. Arbre technologique complet intégré** | Montre immédiatement les prérequis et la progression. | Trop large pour ce besoin initial. Utiliser le lien vers l’écran technologique natif depuis le panneau de détails. |

Le support du type `technology` et des filtres de prototype est confirmé par l’API. Leur rendu, la commodité de la recherche localisée et les règles effectives de filtrage dans ce dialogue restent à vérifier en jeu. Les filtres de prototype ne remplacent pas le contrôle de l’état de la force. [ElemType](https://lua-api.factorio.com/latest/concepts/ElemType.html), [LuaGuiElement](https://lua-api.factorio.com/latest/classes/LuaGuiElement.html#elem_filters).

### Parcours proposé

Dans l’ajout d’un objectif, deux choix explicites : **Produits** et **Technologies**. Les anciennes fioles par durée disparaissent des nouveaux choix.

Après sélection, le panneau affiche :

| Élément | Présentation |
|---|---|
| Technologie | Icône native, nom traduit, niveau lorsque pertinent, lien vers l’écran du jeu |
| Cout par unité | Icônes des packs avec **chaque quantité**, même quand elle vaut 1 |
| Temps | « 30 s par unité à vitesse 1 », séparé du temps nécessaire à la recherche entière |
| Cout total | Unités nécessaires au niveau courant et formule éventuelle |
| État | En cours, accessible, prérequis manquants, déjà recherchée ou désactivée |
| Objectif | Débit en **unités de recherche par minute**, ou capacité définie par nombre de laboratoires |
| Science | Qualité des packs configurée sur la ligne, distincte de la qualité du laboratoire |

Les technologies futures restent planifiables : un prérequis manquant est une information, pas une suppression automatique du catalogue. Une technologie désactivée, cachée ou recherchée doit suivre une politique de visibilité explicite ; les technologies cachées sont exclues par défaut. Une recherche par déclencheur ou sans laboratoire compatible explique pourquoi elle ne peut pas devenir une ligne de laboratoire.

La ligne du tableau principal présente la technologie dans la colonne de recette, les laboratoires dans la colonne machine et les ingrédients réellement consommés dans leur colonne habituelle. Le débit crédité n’est pas nommé « packs/min » : avec des ratios 1/2/3/6, chaque pack a son propre débit.

**Première livraison :** sélection exacte, débit/capacité et information sur le cout total. Le calcul « terminer en N minutes », le niveau futur arbitraire et la progression restante forment une extension séparée. Cette séparation évite de transformer la sélection en ordonnanceur de recherches.

## Modèle et calcul proposés

### Identité par technologie, compatibilité par ensemble exact de packs

Pour chaque technologie de laboratoire exploitable, produire :

- Une recette interne `impostor-technology-<technology.name>`, avec `technology_name`, nom et icône technologiques, durée exacte et ingrédients exacts.
- Un produit virtuel `custom-technology-<technology.name>`, de type interne `entity`, représentant **une unité de cette technologie**. Il n’a pas de qualité propre.
- Une catégorie de laboratoire fondée sur l’ensemble exact des noms de packs nécessaires. Les technologies de cet ensemble peuvent partager la catégorie tout en conservant leurs recettes et produits distincts.

La clé canonique d’un ensemble trie les noms et les encode sans ambiguïté ; une concaténation par tirets est insuffisante pour garantir cette propriété avec des noms de mods. Les quantités et la durée restent dans la recette, puisqu’elles ne déterminent pas quels packs un laboratoire accepte.

Pour chaque catégorie, admettre un laboratoire si ses entrées contiennent **tous les packs requis**. Conserver les règles existantes de disponibilité, d’effets, de modules, de qualité et de surface des machines. Il n’est pas nécessaire de créer une copie de recette pour chaque laboratoire.

Ainsi, même deux technologies avec exactement les mêmes packs et la même durée restent deux objectifs distincts. Le solveur ne peut plus satisfaire l’objectif de l’une avec la recette de l’autre. Les [clés de flux actuelles](../modfiles/backend/calculation/structures.lua) utilisent déjà `type/name`, ce qui permet cette séparation sans nouvelle dimension globale.

Les produits technologiques restent utilisables par `FactoryItem`, import/export et copier-coller. Ils sont exclus **du sélecteur ordinaire** par leur métadonnée technologique ; ne pas employer aveuglément `hidden=true`, car `FactoryItem:paste()` rejette les produits cachés. Le sélecteur dédié choisit le produit généré correspondant. Aucun nouveau type de prototype global `technologies` n’est nécessaire au premier lot.

### Conserver les coefficients déjà nécessaires

Les ingrédients bruts du prototype sont des quantités de science par unité, et non nécessairement des objets entiers. Le générateur actuel convertit déjà ces quantités par la durabilité ou la capacité de science ; `quality.lua` adapte cette capacité à la qualité choisie. Cette conversion doit rester séparée du cout brut présenté dans le panneau.

Pour une ligne homogène, avec un débit crédité `R` en unités/s, une durée `t` en secondes, une vitesse effective `s`, une productivité `p`, une consommation relative de science `d` et une capacité de science par objet `Cᵢ` :

```text
cycles de laboratoire/s = R / (1 + p)
laboratoires nécessaires = R × t / [s × (1 + p)]
objets du pack i/s = R × quantitéᵢ × d / [Cᵢ × (1 + p)]
```

Ce sont les équations du modèle proposé, à confronter aux laboratoires natifs. `s` inclut les effets applicables et le bonus de vitesse de la force. `d` doit suivre les règles natives du laboratoire et son éventuel modificateur de qualité. La productivité ne doit pas être appliquée à la fois au débit cible et aux coefficients.

Exemple synthétique, sans bonus, capacité 1 et consommation 100 % : à 60 unités/min, une technologie aux ratios 1/2/3/6 consomme respectivement **60/120/180/360 objets/min**. Si elle dure 30 s par unité et que le laboratoire a une vitesse de 1, il faut 30 laboratoires. Il s’agit d’un résultat algébrique de contrôle, pas d’une mesure de partie.

Conserver la clé de bonus global `custom-research` pour la productivité des laboratoires ; elle ne sert plus d’identité d’objectif. La qualité améliore les capacités pertinentes des packs et machines, sans créer une « technologie de qualité supérieure ». La qualité des packs par ligne reste le contrat existant ; des mélanges indépendants pack par pack demanderaient une conception supplémentaire.

### Cout total, niveaux et progression

La recette représente une unité : son cout ne doit jamais être multiplié par le nombre total d’unités de la technologie. Ce nombre sert à l’information et, ultérieurement, à convertir une durée d’achèvement en débit cible.

Pour le niveau courant, lire le cout depuis `LuaTechnology`. Pour un futur niveau choisi, évaluer la formule avec Factorio, puis vérifier le multiplicateur, les arrondis et les bornes contre un cas natif avant de proposer ce mode. Ne jamais modifier `technology.level` pour obtenir un cout : cela changerait la progression de la force.

Un futur objectif d’achèvement devra mémoriser le niveau choisi et la durée cible, et dériver son débit. Pour une progression restante, lire `force.research_progress` si la technologie est en cours, sinon `technology.saved_progress`. L’actualisation doit être explicite ou limitée au mode de suivi ; un plan de dimensionnement ne doit pas changer automatiquement de niveau quand la partie progresse. [Contrats de progression](https://lua-api.factorio.com/latest/classes/LuaTechnology.html#saved_progress), [recherche courante](https://lua-api.factorio.com/latest/classes/LuaForce.html#research_progress).

Plusieurs technologies dimensionnées simultanément décrivent des capacités ou des ateliers distincts. Leur total ne représente pas automatiquement le temps d’une file de recherche utilisant les mêmes laboratoires.

## Sauvegardes et anciens plans

Les anciens noms ne contiennent pas la technologie choisie. Une correspondance unique de durée, ingrédients et quantités peut identifier une candidate, mais elle ne prouve pas l’intention initiale ; un groupe issu d’une union peut même ne correspondre à aucune technologie.

**Politique recommandée : conserver les anciens objectifs et lignes comme références à convertir, sans substitution automatique.** Afficher « Ancienne recherche : choisissez une technologie » et ouvrir le nouveau sélecteur. Préfiltrer les candidates lorsqu’une correspondance exacte existe, tout en laissant le choix explicite.

Lors du remplacement, convertir ensemble le produit cible et ses lignes ; conserver le débit en unités de recherche, les paramètres de laboratoire, modules, diffuseurs et qualité lorsqu’ils restent compatibles. Recalculer et signaler les paramètres devenus incompatibles. Les anciens produits ne doivent pas coexister silencieusement avec un nouvel objectif qui leur serait supposé équivalent.

Le mécanisme existant conserve les prototypes introuvables sous forme simplifiée, mais une réparation générique peut supprimer des objets irrécupérables. Il faut donc ajouter une action dédiée de conversion dans `production_box.lua`, avant cette réparation. Préserver également les anciens noms dans les sous-étages, les choix de flux, les imports et les exports.

**Ordre à respecter :** `handle_configuration_change()` reconstruit les prototypes avant d’appliquer les migrations. Une conversion qui aurait besoin des anciennes valeurs doit donc disposer de ces références encore portées par les objets, ou capturer les informations avant leur remplacement. Les imports anciens ne contiennent généralement que les noms simplifiés : ne pas promettre de reconstituer des coefficients absents. [Initialisation](../modfiles/backend/init.lua), [migrateur](../modfiles/backend/migrations/migrator.lua), [réparation d’usine](../modfiles/ui/main/production_box.lua).

Si un mod retire ou renomme une technologie, conserver son nom et rendre la sélection introuvable explicite. Si les couts changent, régénérer les coefficients depuis le nouveau prototype et invalider les caches. Ni une formule ni une référence à un objet `LuaTechnology` ne remplace une identité sauvegardée par nom.

## Lots d’implémentation et critères de sortie

| Lot, dans l’ordre | Fichiers principaux | Critère de sortie |
|---|---|---|
| **1. Valider le parcours visuel** | Prototype graphique isolé du dialogue ; données runtime réelles | Capture du choix natif et du panneau sur base, Space Age et pYanodon ; décision A ou B fondée sur la recherche, les longues listes, les ratios et les états réellement affichés. |
| **2. Remplacer la génération** | `generator.lua`, `generator_util.lua`, `prototyper.lua` | Une recette et un produit distincts par technologie ; aucun regroupement des couts ; laboratoires compatibles selon les packs réellement requis ; noms stables après changement d’ordre. |
| **3. Intégrer le sélecteur** | `picker_dialog.lua`, nouveau `technology_dialog.lua`, `recipe_dialog.lua`, `production_table.lua`, textes de locale | Ajout et édition d’un objectif technologique, détails exacts, icônes natives, débit/capacité ; anciennes fioles absentes du catalogue de nouveaux objectifs. |
| **4. État et recalcul** | `availability.lua`, `district_info.lua`, `event_handler.lua`, coefficients existants | État propre à chaque force ; informations traduites ; recalcul après changements pertinents de bonus, force ou modset ; absence de double comptage de qualité ou productivité. |
| **5. Migration et persistance** | migration enregistrée, `FactoryItem.lua`, `Recipe.lua`, `production_box.lua`, import/export | Réouverture et conversion explicite des plans anciens ; aucun remplacement arbitraire ni suppression involontaire ; technologie disparue conservée comme référence à traiter. |
| **6. Validation et livraison** | suites `generator`, `quality`, interface et persistance ; `tests/validation/package.py` | Matrice ci-dessous satisfaite, captures inspectées et archive construite avec le contrat du dépôt. |

Les lots 2 à 5 doivent être terminés avant de livrer la fonctionnalité. Des commits intermédiaires documentent les changements, mais une version distribuée ne doit pas contenir de nouveaux objectifs incompatibles avec une migration encore absente. Les icônes par durée de `research_icons.lua` peuvent ensuite être retirées ou limitées au diagnostic des anciennes recherches ; le pictogramme de bonus global reste utile.

Le gestionnaire actuel de fin/inversion de recherche ne programme une mise à jour que pour certains effets, dont la productivité minière, la productivité des recettes et le déverrouillage de qualité. Le lot 4 doit vérifier aussi les effets de vitesse et de productivité des laboratoires, ainsi que le rafraichissement du panneau. Toute actualisation nécessaire reste ciblée sur les plans concernés.

## Matrice de validation à exécuter

| Famille | Cas et résultat attendu |
|---|---|
| Identité | Deux technologies aux mêmes couts gardent leurs noms et objectifs distincts ; l’une ne peut pas satisfaire le débit de l’autre. |
| Combinaisons | Rouge/vert/bleu/blanc de Robotique logistique en Space Age ; packs 1+2 contre 1+3 ; aucune union ajoutée. |
| Durées | Même ensemble de packs avec plusieurs durées, y compris fractions de seconde et valeurs longues ; aucune durée prédéfinie. |
| Quantités | Cas synthétiques 1/2, 1/2/3 et 1/2/3/6, plus cas réels pYanodon chargés ; chaque quantité et débit restent exacts. |
| Laboratoires | Laboratoire strict, laboratoire avec entrées supplémentaires, laboratoire incompatible et technologie sans machine exploitable ; seul le sous-ensemble requis est consommé. |
| Bonus | Vitesse de force, modules, diffuseurs, productivité globale et consommation de science du laboratoire ; comparaison avec une entité native. |
| Qualité/capacité | Objets de science ordinaires et outils à durabilité, qualités non neutres, laboratoire avec consommation réduite ; conserver les assertions du cas `research-durability`. |
| Technologies particulières | Déclencheur, cachée, désactivée, déjà recherchée, prérequis manquants, niveau fini et infini, multiplicateur de cout et exception au multiplicateur. |
| Solveurs | Débits ordinaires dans les moteurs existants ; flux qualifiés dans Simplex ; diagnostic conservé pour les moteurs ne prenant pas en charge ces flux. |
| Persistance | Sauvegarde/rechargement, import/export, copier-coller, sous-étages, choix de flux, ancienne union sans candidate, retrait puis retour d’un mod, modification de cout. |
| Interface | Noms français et autre langue, traduction pas encore disponible, ratios visibles, modification de sélection, filtres et absence de résultat ; captures du rendu réel. |
| Grand modset | Catalogue runtime complet du modset pYanodon testé ; profils natifs de génération, ouverture et filtrage, avec répétitions et méthode publiée avant tout chiffre. |

Le test natif réalisé aujourd’hui confirme le problème de représentation. La réussite du futur modèle, sa performance sur pYanodon et son confort visuel restent des critères de cette campagne à venir.
