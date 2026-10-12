# Apports de sw-rates et choix du premier solveur

**Recommandation : prendre les principes de calcul de sw-rates, puis implémenter d’abord la qualité dans le Simplex existant de Factory Planner.** Ne pas remplacer son moteur numérique ni ajouter une dépendance obligatoire à sw-rates. Les modèles, coefficients et résultats qualifiés seront communs ; Gaussien puis séquentiel pourront être adaptés ensuite.

La [comparaison complémentaire de Helmod, YAFC CE, Foreman2, FactorioLab et Upcycle](04-autres-solveurs-qualite.md) conforte ce choix. Helmod montre aussi un support dans un moteur algébrique : le Simplex est recommandé pour le périmètre de FP, sans affirmer que les autres algorithmes seraient incompatibles avec la qualité.

## Méthode et versions examinées

Lecture de la copie locale `/Users/francoisdevemy/PycharmProjects/py/sw-rates`, de la source publique complète et des publications du Mod Portal. GitHub confirme que `SWeini/sw-rates` est le dépôt original, pas un fork. Le dossier local est resté inchangé, avec ses fichiers non suivis préexistants.

| Source | Commit et date | Versions déclarées |
| --- | --- | --- |
| Copie locale, branche `main` | `92cf646`, 15 juillet 2025 | Bibliothèque **0.4.0**, Extreme **0.3.0**, Factorio 2.0. |
| `main` officiel actuel | `3bc2074e28a9a0b53c2ba337630d3a1d4af3e75c`, 22 aout 2026 | Bibliothèque **0.4.17**, Extreme **0.3.9**, Factorio 2.0. |
| **Branche officielle `2.1`** | **`2c478700a9b4f0b0c30a20686cadb19e3a307ac5`**, 24 septembre 2026 | Bibliothèque **0.5.6**, Extreme **0.4.1**, Factorio 2.1 ; bibliothèque requérant `base >= 2.1.20`. |

Les versions de la branche `2.1` correspondent aux dernières publications renvoyées par le portail au moment de l’examen. Le `main` officiel ne représente donc pas la source publiée pour Factorio 2.1. Sources : [dépôt](https://github.com/SWeini/sw-rates), [source 2.1 inspectée](https://github.com/SWeini/sw-rates/tree/2c478700a9b4f0b0c30a20686cadb19e3a307ac5), [bibliothèque publiée](https://mods.factorio.com/mod/sw-rates-lib), [Extreme publié](https://mods.factorio.com/mod/sw-rates-calc-extreme).

Deux essais mathématiques ont été exécutés hors jeu avec le fichier Simplex original de cette branche, sous Lua 5.5.0 : un réemploi de coproduit et une boucle dissipative. Les coefficients sont synthétiques, les solutions sont connues par calcul algébrique. Ce sont **deux vérifications ciblées de construction du modèle**, pas un échantillon représentatif, un comparatif de performance ou une validation de la qualité dans Factorio. Aucun mod n’a été installé et aucune partie n’a été ouverte.

## 1. La séparation utile : débit par configuration, puis équilibrage

`sw-rates-lib` calcule les entrées et sorties d’une configuration de machine ; `sw-rates-calc-extreme` fournit l’interface et construit un problème linéaire. La qualité intervient principalement dans la première étape, avant la résolution.

| Élément | Implémentation inspectée | Idée à reprendre dans Factory Planner |
| --- | --- | --- |
| Identité d’objet | `sw-rates-lib/nodes/item.lua` porte le prototype et la qualité ; son ID les distingue. | Un flux normal et un flux rare sont des inconnues/bilans différents, même si leur prototype d’objet est partagé. |
| Identité de fluide | `nodes/fluid.lua` porte le prototype et la température. | La qualité n’est pas ajoutée aux fluides ; la gestion des températures reste distincte. |
| Qualité de recette | La configuration de machine possède sa propre `recipe_quality`, séparée de la qualité de machine. | Ajouter la qualité sur `Recipe` ; ne pas déduire celle-ci de la machine. |
| Quantité des produits réels | `calculate_recipe_products` appelle `recipe.get_product_amount(index, productivity_bonus)`. | Pour une vraie recette, utiliser l’API moteur plutôt que réimplémenter toutes les combinaisons de probabilités et productivité. |
| Qualité des ingrédients réels | `calculate_recipe_ingredients` appelle `get_ingredient_quality`. | Respecter les règles modifiées avec les indices du prototype original. |
| Qualité des produits réels | `get_product_quality`, test `affected_by_quality`, distribution bornée par produit. | Séparer qualité de départ du produit et effets du tirage ; vérifier cette composition dans le moteur. |
| Produits synthétiques | Parcours `calculate_products` et ajustements de qualité séparés. | Factory Planner a déjà des recettes synthétiques : elles ont besoin d’un traitement explicite, pas d’un faux prototype réel. |
| Bornes et chaines | `scripts/quality.lua` parcourt `next`/`previous` et identifie la chaine ; il regroupe les résultats qui atteignent la même qualité. | Ne pas ajouter un décalage à l’ID global trié des qualités. Fusionner les flux après leurs transformations. |
| Équilibrage | `scripts/sheet.lua` crée une variable par configuration et une contrainte par flux choisi. | Les produits de qualité deviennent simplement des lignes distinctes du bilan matriciel. |
| Contrôle des intermédiaires | Un intermédiaire peut être explicitement équilibré ou laissé libre dans l’interface. | Rendre explicite le choix entre équilibre interne obligatoire et surplus/besoin externe autorisé, par qualité. |

Références précises : [calculs de recette et distribution](https://github.com/SWeini/sw-rates/blob/2c478700a9b4f0b0c30a20686cadb19e3a307ac5/sw-rates-lib/scripts/configuration-util.lua#L199), [ajustements de qualité](https://github.com/SWeini/sw-rates/blob/2c478700a9b4f0b0c30a20686cadb19e3a307ac5/sw-rates-lib/scripts/quality.lua), [identité des objets](https://github.com/SWeini/sw-rates/blob/2c478700a9b4f0b0c30a20686cadb19e3a307ac5/sw-rates-lib/nodes/item.lua), [construction du modèle](https://github.com/SWeini/sw-rates/blob/2c478700a9b4f0b0c30a20686cadb19e3a307ac5/sw-rates-calc-extreme/scripts/sheet.lua).

### Différences qui empêchent une reprise globale

Extreme part de **machines sélectionnées dans la partie** et borne les variables par leur nombre disponible. Il maximise leur utilisation. Factory Planner part d’un **objectif de production** et recherche les machines nécessaires. Reprendre l’objectif et les bornes d’Extreme donnerait donc un comportement différent de celui demandé. Le [manuel d’Extreme](https://github.com/SWeini/sw-rates/blob/2c478700a9b4f0b0c30a20686cadb19e3a307ac5/sw-rates-calc-extreme/docs/README.md) explique explicitement cette différence.

La bibliothèque gère aussi des alternatives de configuration, des entités existantes, le suivi de flux physiques et des surfaces. Factory Planner a ses modèles persistants, recettes synthétiques, lieux et sous-étages. Ajouter une dépendance à toute cette bibliothèque exigerait un adaptateur important et ne ferait pas disparaitre les adaptations des modèles/UI. **Reprendre les principes et petits traitements nécessaires est plus ciblé.** La licence du dépôt est MIT ; toute reprise de code devra conserver l’attribution applicable.

## 2. Ce qu’il faut actualiser, même depuis la source 2.1

La bibliothèque 2.1 utilise les fonctions natives pour les quantités et qualités de base des recettes, mais **calcule encore manuellement la distribution de qualité**. Sa fonction traite effets positifs et négatifs, probabilités de chaine, bornes, déblocages et nombre maximal de sauts. Elle est plus complète que la fonction expérimentale de Factory Planner, sans constituer une preuve de comportement du moteur.

L’API Factorio 2.1.20 expose désormais `LuaQualityPrototype.get_roll_chances`. La recommandation reste de l’utiliser, en conservant la validation des bornes propres aux produits et de leur ordre d’application. La version sw-rates fournit un cas de référence concret : elle résout d’abord la qualité de base via `get_product_quality`, puis applique une distribution qui s’arrête aux bornes du produit. Tester cette composition et la comparaison avec une distribution native suivie d’un regroupement aux bornes au jalon A, avant de décider ce qui doit rester dans notre adaptateur.

La copie locale de 2025 n’a pas ces adaptations 2.1 : elle emploie notamment `product.probability`, ne résout pas les contraintes de chaque produit avec les nouvelles méthodes et possède un calcul plus ancien de probabilités. Il faut consulter la branche **2.1**, pas copier uniquement les fonctions locales.

Les étapes synthétiques restent à vérifier séparément. Par exemple, le calcul de recherche dans la source 2.1 porte encore un travail à faire sur la consommation de science selon la qualité ; la décomposition générique conserve la qualité entrante sans résoudre les champs `spoil_quality_*`. Ces limites statiques ne remettent pas en cause son intérêt comme référence d’architecture, mais empêchent de prendre « sw-rates supporte la qualité » comme preuve de tous les cas particuliers.

## 3. Quel solveur est le plus simple pour le premier périmètre ?

Comparaison qualitative fondée sur les moteurs 2.1.18 inspectés. Aucune durée d’implémentation, performance ou taille de modification n’a été mesurée.

| Moteur FP | Simplicité d’ajout dans les coefficients | Difficulté pour le besoin réel | Avis |
| --- | --- | --- | --- |
| **Simplex** | Déjà alimenté par maps communes ; les lignes du tableau représentent des flux quelconques. | Non-négativité et surplus sont déjà modélisés. Restent à vérifier l’importation d’intermédiaires, les objectifs, poids et caches. | **Meilleur premier périmètre** pour réemploi des qualités et boucles. |
| **Gaussien** | L’algèbre accepte elle aussi plusieurs qualités comme plusieurs équations. | Les objets libres et diagnostics portent encore des prototypes seuls ; davantage de configuration utilisateur peut être nécessaire. Des systèmes sur/sous-déterminés ou à solution négative doivent être traités explicitement. | **Deuxième moteur** ; pourrait être simple sur des cas très contrôlés, mais moins direct pour une première expérience avec coproduits multiples. |
| **Séquentiel** | Peut utiliser les nouveaux coefficients sans changer l’algèbre matricielle puisqu’il n’en a pas. | Il parcourt les lignes dans un ordre et ne résout pas les boucles simultanément. Des demandes de plusieurs qualités produites ensemble peuvent dépendre de l’ordre et de la priorité choisie. | **Dernier**, car l’extension à tous les scénarios demandés serait moins ciblée. |

Le Gaussien n’est donc pas déclaré intrinsèquement « plus difficile » comme algorithme. Le choix du Simplex tient au **besoin de surplus, boucles et quantités non négatives**, ainsi qu’au nombre de parcours spécifiques à adapter dans le Gaussien. Remplacer le Simplex de FP par celui de sw-rates n’apporte aucun bénéfice démontré : le cout principal est la représentation des flux et des contraintes, pas l’écriture d’un autre algorithme numérique.

La première livraison peut exiger **Simplex dans tous les étages d’une usine qualité** pour limiter les interactions à valider. Une usine ordinaire conserve ses moteurs actuels. Si un plan de qualité est importé ou configuré sur un autre moteur, afficher un diagnostic et proposer un passage explicite à Simplex ; ne pas ignorer la qualité ni afficher des résultats anciens comme valides.

## 4. Deux essais algébriques ciblés

Méthode : deux problèmes artificiels, une variable réelle non négative par ligne, contraintes exactes, objectif de minimisation de la somme des variables, solveur `simplex.lua` original de sw-rates 2.1. Les coefficients de qualité sont choisis pour faciliter le calcul ; ils ne proviennent pas d’une mesure du jeu.

### Réemploi d’un coproduit

Une unité de producteur fournit 0,9 unité normale et 0,1 unité peu commune. Le consommateur utilise 2 unités peu communes pour fournir une unité du produit visé. La cible est 1 unité ; la production normale peut sortir du système.

Équations : `0,1 × producteur − 2 × consommateur = 0` et `consommateur = 1`.

Résultat algébrique et résultat du solveur : **20 producteurs et 1 consommateur**, avec **18 unités normales de surplus**. Les qualités distinctes suffisent à empêcher le consommateur d’utiliser ces 18 unités normales.

### Réemploi avec recyclage dissipatif

Même modèle, avec un recycleur consommant une unité normale et retournant 0,2 normale et 0,05 peu commune. Toutes les sorties normales sont maintenant contraintes à l’équilibre.

Équations supplémentaires : `0,9 × producteur − 0,8 × recycleur = 0` et `0,1 × producteur + 0,05 × recycleur − 2 × consommateur = 0`, toujours avec `consommateur = 1`.

Résultat algébrique et résultat du solveur : **12,8 producteurs, 14,4 recycleurs et 1 consommateur**. Le bilan est fini et les pertes de recyclage sont prises en compte. Ce cas illustre qu’une boucle moyenne à configuration fixe peut rester linéaire ; il ne valide ni les règles réelles du recycleur ni les frontières de sous-étages de FP.

Le [diagnostic reproductible](verification/README.md) et son script sont conservés dans le dossier de documents. Ces essais ne testent pas le Simplex de FP : leur rôle est d’illustrer et vérifier le modèle mathématique repris de sw-rates.

## 5. Conséquences sur le plan

- Première livraison A–H : modèle qualifié, coefficients fiables, **Simplex**, objectifs par qualité, consommation des coproduits, boucle sur un étage, importations explicites et interface vérifiée.
- Lot I indépendant : **Gaussien**, puis étages mixtes validés, puis **séquentiel** dans son périmètre propre.
- Réutilisation la plus utile : séparation des calculs de débits et de résolution, méthodes natives sur les recettes réelles, contrainte explicite par intermédiaire, identité des flux et parcours des chaines.
- Reprises évitées : architecture d’entités sélectionnées, objectif de maximisation de leur utilisation, algorithme numérique concurrent et ancien calcul manuel 2.0.

Ce choix permet de livrer une fonctionnalité utilisable au lieu d’attendre que les trois moteurs, leurs diagnostics et tous leurs parcours soient adaptés simultanément.
