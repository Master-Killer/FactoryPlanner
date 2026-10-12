# Analyse du support complet de la qualité

**Décision recommandée : conserver les trois solveurs et leur architecture 2.1.18, enrichir l’identité des flux, et calculer leurs coefficients de qualité à un point commun avant la résolution.** Adapter les éléments utiles du travail public de `vapopescu` ; ne pas fusionner sa branche ancienne en bloc et ne pas recopier son calcul manuel des probabilités.

Après examen de `sw-rates` et précision du besoin, **la première livraison qualité est recommandée sur Simplex seul**. Conserver les autres moteurs n’implique pas de les adapter et valider dès cette livraison. Le [comparatif dédié](03-sw-rates-et-choix-du-solveur.md) détaille le choix et distingue la simplicité du calcul matriciel de celle du parcours utilisateur.

## Méthode, sources et limites

Analyse statique du tag officiel `v2.1.18`, de la branche officielle `master` et de deux branches publiques de `vapopescu`. Le périmètre suit le parcours complet des données : prototypes, recettes configurées, coefficients, solveurs, résultats, districts, interface, sauvegardes et interactions avec le jeu.

Les chemins de code des tableaux sont relatifs au dossier `modfiles` de cette copie dédiée. L’examen complémentaire de `sw-rates` concerne la copie locale ancienne et les branches officielles `main` et `2.1` ; leurs versions et deux essais mathématiques ciblés sont documentés séparément.

La recherche GitHub `repo:ClaudeMetz/FactoryPlanner quality` a renvoyé **48 résultats**, tous reçus sur une page, sans résultat partiel indiqué par l’API. Ce nombre mesure les résultats de cette requête, pas le nombre de fonctionnalités ou de défauts. Les discussions des tickets qualité et des prérequis sélectionnés ont été téléchargées avec leurs commentaires ; les quantités de commentaires annoncées et reçues ont été comparées. Les six PR ouvertes renvoyées par l’API ont été examinées pour leurs objectifs et fichiers concernés. Les recherches ont aussi porté sur les commentaires des PR et les branches du contributeur.

L’API Factorio a été vérifiée dans les spécifications JSON **2.1.20**, version minimale requise par le mod. Les documents `latest`, également consultés, décrivaient **2.1.21** ; les recommandations ci-dessous reposent sur les API déjà présentes en 2.1.20. Sources : [runtime 2.1.20](https://lua-api.factorio.com/2.1.20/runtime-api.json), [prototypes 2.1.20](https://lua-api.factorio.com/2.1.20/prototype-api.json).

Une reproduction ciblée de la fonction de distribution de la branche expérimentale utilise **quatre entrées déterministes**, deux prototypes synthétiques, Lua **5.5.0**, effets 0, +0,1, −0,1 et +2. Deux modèles linéaires synthétiques ont aussi été résolus avec le Simplex de `sw-rates` ; leur méthode et résultats figurent dans le comparatif. Ce ne sont ni des échantillons représentatifs de parties, ni des benchmarks, ni une validation dans Factorio. Les autres constats sont statiques ou documentaires. Aucun essai en jeu et aucune suite Factorio n’ont été lancés.

Discord n’a pas été consulté. La recherche de plugins n’a pas trouvé de connexion Discord adaptée ; l’utilisateur a demandé de poursuivre avec le code et GitHub. Aucun message externe n’a été envoyé.

## 1. Besoin et contrat fonctionnel

Le planificateur doit distinguer la **qualité de la machine**, la **qualité des modules**, la **qualité configurée de la recette** et les **qualités des produits obtenus**. Ce sont des dimensions indépendantes.

Une ligne configurée pour fabriquer avec des ingrédients normaux peut, avec des modules de qualité, produire des objets normaux et des objets de qualités supérieures. D’autres lignes peuvent consommer ces sorties exactes. Le solveur doit calculer les nombres de machines, les besoins externes et les surplus de chaque qualité, sans faire consommer un objet normal par une recette exigeant un objet peu commun.

Le calcul porte sur des **débits moyens à long terme**. Il ne garantit pas l’absence de pénurie momentanée, de saturation de stockage ou de blocage de convoyeur dans une partie : la production de qualité reste probabiliste. Les priorités de circuits et producteurs de secours ne doivent pas être implicitement simulés par un simple bilan moyen.

Les modules restent choisis par l’utilisateur. L’optimisation automatique de leur combinaison, du choix des recettes ou d’un nombre entier optimal de machines est un autre problème et n’est pas nécessaire pour ce besoin.

## 2. État de la source 2.1.18

### Parcours actuel et conséquences

```mermaid
flowchart LR
  A[Prototypes Factorio] --> B[Générateur de recettes]
  B --> C[Recette configurée et machines]
  C --> D[Coefficients communs par machine]
  D --> E[Séquentiel / Gaussien / Simplex]
  E --> F[Résultats par ligne et étage]
  F --> G[Interface et bilans de district]
  C --> H[Sauvegarde / export / copie]
```

| Zone et points d’entrée | Constat vérifié | Conséquence pour la qualité |
| --- | --- | --- |
| `backend/handlers/generator_util.lua` : `generate_formatted_product`, `combine_identical_products`, `format_recipe` | Les produits sont ramenés à une quantité moyenne et une quantité affectée par la productivité. Les propriétés de qualité des produits ne sont pas conservées. Les doublons sont fusionnés par type et nom. | Deux résultats portant le même nom mais des règles de qualité différentes deviendraient indistinguables. Préserver leurs règles et leur provenance avant le regroupement. |
| `backend/handlers/generator.lua` : recettes standard et recettes synthétiques | `can_set_quality` n’est pas enregistré sur les recettes FP. Le générateur fabrique aussi des recettes d’extraction, culture, lancement, décomposition, recherche et énergie. | Définir explicitement les règles de chaque catégorie ; les recettes synthétiques n’ont pas toutes un `LuaRecipePrototype` équivalent. |
| `backend/data/Recipe.lua` : `build_items` | Des ingrédients et produits de même nom sont compensés avant le calcul des effets. Une priorité est stockée comme prototype seul. | Compenser uniquement des flux de même qualité après résolution de leurs règles. Une priorité doit identifier une qualité précise. |
| `backend/calculation/structures.lua` : `pack_item`, `unpack_item` | Clé `type/name`, sans qualité. La température est déjà encodée dans les noms de fluides. | Étendre l’identité des objets solides sans perdre la température des fluides ni modifier les vrais noms Factorio. |
| `backend/calculation/solver.lua` : `factory_products`, `generate_line_data`, `update_object_items`, satisfaction | Les objectifs et ingrédients ne transportent pas de qualité. Le calcul des produits applique la productivité mais pas la distribution de qualité. La reconstruction des résultats retrouve uniquement le prototype. | Ce fichier est le point commun où construire les flux par qualité, puis transmettre des coefficients identiques aux trois solveurs. |
| `backend/data/FactoryItem.lua`, `SimpleItem.lua`, `Fuel.lua` | Pas de qualité explicite sur ces flux. `FactoryItem:paste` détecte les doublons au prototype seul. | Autoriser le même objet comme objectif en plusieurs qualités ; conserver celles-ci dans la copie, la validation et la sérialisation. |
| `backend/calculation/gaussian_engine.lua`, `backend/data/Floor.lua`, `ui/main/solver_bar.lua` | Les objets libres gaussiens et les diagnostics sont des prototypes sans qualité. | Remplacer ces références par des identités de flux ; libérer le fer rare sans libérer toutes les qualités de fer. |
| `backend/data/DistrictItemSet.lua` | Agrégation indexée par `item.proto`. | Les excédents et déficits de qualités différentes seraient additionnés : utiliser l’identité complète. |
| `ui/dialogs/picker_dialog.lua`, `recipe_dialog.lua`, `backend/handlers/loader.lua` | Sélection, doublons et cartes de recettes reposent sur l’objet de base. | Ajouter une qualité aux objectifs et aux lignes ; filtrer les recettes capables de produire ou consommer le flux sélectionné. |
| `ui/main/production_table.lua`, `item_boxes.lua`, `ui/base/compact_dialog.lua` | La qualité est affichée pour les équipements, pas pour les flux. | Badge et infobulle de qualité sur chaque flux, dans toutes les vues. |
| `util/cursor.lua`, `ui/main/item_boxes.lua` | Des filtres, signaux et combinatoires imposent `quality = "normal"`. Les plans de machines transmettent leur qualité, mais pas celle de la recette. | Propager la qualité aux actions dans le jeu et aux recettes des plans ; vérifier chaque API correspondante. |
| `util/clipboard.lua`, `porter.lua`, migrations, interface distante | Plusieurs parcours reconstruisent ou exportent les objets. Les migrations sont ordonnées par version du mod. | La qualité doit survivre à tous ces parcours ; éviter une conversion silencieuse lors d’un import ancien ou d’un prototype supprimé. |

Ces constats ne sont pas présentés comme des beugues du mod actuel : ils montrent les points à adapter pour une fonctionnalité qu’il ne propose pas encore.

### Ce qui est déjà réutilisable

Les caractéristiques des machines, modules et diffuseurs sont déjà calculées avec leur qualité. Les limites d’effets de la machine sont appliquées dans `Line:summarize_effects()` et `util/effects.lua`. Utiliser l’effet qualité **final après limites**, converti avec `MAGIC_NUMBERS.effect_precision = 10000`, plutôt qu’une somme parallèle des modules.

Le calcul commun `generate_line_data()` fournit des quantités par seconde pour une machine. Les moteurs consomment des maps à clés communes. Pour une configuration fixe de recette, machine et modules, introduire plusieurs qualités ne rend pas ces coefficients dépendants du nombre de machines : les bilans restent linéaires. C’est une propriété du modèle proposé, pas une preuve que toutes les heuristiques actuelles fonctionneront inchangées.

Références du code : [générateur](https://github.com/ClaudeMetz/FactoryPlanner/blob/v2.1.18/modfiles/backend/handlers/generator_util.lua), [recettes](https://github.com/ClaudeMetz/FactoryPlanner/blob/v2.1.18/modfiles/backend/data/Recipe.lua), [structures](https://github.com/ClaudeMetz/FactoryPlanner/blob/v2.1.18/modfiles/backend/calculation/structures.lua), [calcul commun](https://github.com/ClaudeMetz/FactoryPlanner/blob/v2.1.18/modfiles/backend/calculation/solver.lua).

## 3. API natives et règles à respecter

| API ou propriété vérifiée en 2.1.20 | Utilisation proposée | Point à vérifier par un essai moteur |
| --- | --- | --- |
| `LuaQualityPrototype.get_roll_chances(quality_effect, force?)` | Obtenir les probabilités exactes depuis une qualité de départ. Le résultat est une map de probabilités positives dont la somme doit être 1. | Interactions avec les qualités cachées et les configurations de mods ; bornes extrêmes et chaines disjointes. |
| Paramètre `force` de cette méthode | Restreindre aux qualités débloquées. Sans force, toutes sont considérées débloquées. | Distinguer le calcul actuel et une planification future explicite ; afficher ce choix. |
| `LuaRecipePrototype.get_ingredient_quality(index, recipe_quality?)` | Résoudre les qualités exactes des ingrédients d’une recette réelle. | Tester décalages, bornes et indices, notamment lorsque FP réordonne des listes. |
| `LuaRecipePrototype.get_product_quality(index, recipe_quality?)` | Résoudre les qualités de sortie selon les contraintes du produit. | Vérifier l’ordre exact entre tirage, `quality_change`, bornes et `affected_by_quality`. La documentation ne détaille pas tout cet enchainement. |
| `LuaRecipePrototype.get_product_amount(index, productivity?)` | Obtenir la quantité moyenne du produit pour une recette réelle, comme le fait la version 2.1 de `sw-rates`. | Croisement qualité/productivité et conservation de l’index source ; conserver un parcours spécifique pour les recettes synthétiques. |
| `LuaRecipePrototype.can_set_quality` | Autoriser ou désactiver la qualité configurée de la recette. | Une recette limitée à normal peut néanmoins avoir des sorties affectées par l’effet qualité : ne pas confondre les deux autorisations. |
| `ItemProduct.affected_by_quality` | Respecter les produits qui ignorent le tirage de qualité. | Cas mixtes, produit fixe et produit affecté dans une même recette. |
| `quality_min`, `quality_max`, `quality_change` des produits et ingrédients | Gérer les contraintes ajoutées par les mods. | Ne pas remplacer une progression dans une chaine par une addition d’indices triés ou de niveaux numériques. |
| `independent_probability`, `shared_probability`, `extra_count_fraction`, `ignored_by_productivity` | Conserver les quantités moyennes et la portion affectée par la productivité. | Croisement qualité/productivité, produits multiples et résultats portant le même nom avec des règles distinctes. |

L’API des prototypes autorise aussi des effets qualité négatifs si la machine le permet. Le modèle doit les traiter avec l’API native ou refuser explicitement un cas non pris en charge ; il ne doit pas produire une distribution vide ou négative.

Les fluides restent des flux sans qualité, avec leurs températures existantes. Pour les recettes ordinaires, les ingrédients solides correspondent à la qualité configurée ; les API et propriétés spécifiques priment pour les exceptions modifiées. Les qualités d’équipements ne déterminent pas automatiquement la qualité de recette. Références : [qualités runtime](https://lua-api.factorio.com/2.1.20/classes/LuaQualityPrototype.html), [recettes runtime](https://lua-api.factorio.com/2.1.20/classes/LuaRecipePrototype.html), [produits](https://lua-api.factorio.com/2.1.20/types/ItemProductPrototype.html), [ingrédients](https://lua-api.factorio.com/2.1.20/types/ItemIngredientPrototype.html), [effets](https://lua-api.factorio.com/2.1.20/types/EffectReceiver.html), [règles générales](https://wiki.factorio.com/Quality).

**Incertitude à lever avant l’implémentation des sorties :** utiliser les probabilités natives, puis les fonctions natives de résolution des qualités, semble limiter fortement le code nécessaire. Mais leur composition pour un produit contraint doit être vérifiée dans Factorio ; le plan ne transforme pas cette hypothèse en formule réputée exacte.

## 4. Travaux GitHub existants

### Tickets et décisions utiles

| Référence | État observé | Ce qu’elle apporte au plan |
| --- | --- | --- |
| [#576](https://github.com/ClaudeMetz/FactoryPlanner/issues/576) | Ouvert | Point de regroupement du support qualité ; proposition de regrouper visuellement les qualités et d’en montrer le détail. Le mainteneur attend d’autres améliorations des solveurs. |
| [#577](https://github.com/ClaudeMetz/FactoryPlanner/issues/577) | Ouvert | Modèle de produits distincts par qualité. Le mainteneur insiste sur les répercussions dans les structures, accès et solveurs. La demande initiale était plus limitée que le besoin présent. |
| [#384](https://github.com/ClaudeMetz/FactoryPlanner/issues/384) | Fermé | Ancienne demande complète, remplacée par #577 ; sa fermeture ne signifie pas que le support est livré. |
| [#578](https://github.com/ClaudeMetz/FactoryPlanner/issues/578) | Fermé | Confirme que l’effet qualité affiché n’est pas actuellement appliqué aux flux ; une simple baisse du débit normal est jugée insuffisante. |
| [#840](https://github.com/ClaudeMetz/FactoryPlanner/issues/840) | Ouvert | Feuille de route commune aux solveurs, calcul par entrées et qualité. |
| [#814](https://github.com/ClaudeMetz/FactoryPlanner/pull/814), [#873](https://github.com/ClaudeMetz/FactoryPlanner/pull/873) | Intégrés dans la base inspectée | Centralisation des clés et opérations communes : avantage concret de partir de la 2.1.18. |
| [#835](https://github.com/ClaudeMetz/FactoryPlanner/pull/835) | Intégré | `SimpleItem:pack()` ; motivation explicite de représenter les objets libres gaussiens par `SimpleItem`. Cette seconde étape n’est pas réalisée dans la 2.1.18. |
| [#768](https://github.com/ClaudeMetz/FactoryPlanner/issues/768) | Fermé, implémenté en 2.1.17 | Solveur et configuration par étage : conserver cette organisation. |
| [#843](https://github.com/ClaudeMetz/FactoryPlanner/issues/843) | Ouvert | Projet de remplacer la séparation produits/sous-produits par des statuts de consommation et de surplus. Prévoir la compatibilité, sans inclure toute cette refonte dans la qualité. |
| [#87](https://github.com/ClaudeMetz/FactoryPlanner/issues/87), [#866](https://github.com/ClaudeMetz/FactoryPlanner/issues/866) | Ouverts | Contraintes par entrées et poids Simplex ; utiles pour orienter les surplus et les importations de chaque qualité. |
| [#631](https://github.com/ClaudeMetz/FactoryPlanner/issues/631), [#605](https://github.com/ClaudeMetz/FactoryPlanner/issues/605) | Fermés | Effets des équipements et risque de supposer que normal équivaut toujours au niveau zéro. Ne pas réintroduire de multiplicateurs codés en dur. |

Dans #873, `vapopescu` indique conserver des travaux liés à la qualité en attente. La recherche de ses branches publiques a effectivement retrouvé un travail substantiel.

### Branche publique `vapopescu/FactoryPlanner:implement_quality`

État inspecté : **`7b6fd8214c804e65df3d4e443f5b382754728c14`**, dernier commit daté du **12 septembre 2026**. Base commune avec la 2.1.18 : **`2bc4292a`**, la refonte #873 du même jour. Voir la [branche](https://github.com/vapopescu/FactoryPlanner/tree/7b6fd8214c804e65df3d4e443f5b382754728c14) et son [calcul de probabilités](https://github.com/vapopescu/FactoryPlanner/blob/7b6fd8214c804e65df3d4e443f5b382754728c14/modfiles/backend/calculation/solver_util.lua#L40).

Elle contient des qualités sur les objectifs, recettes, résultats et carburants, une nouvelle clé du solveur, une distribution des produits, des sélecteurs de qualité, des bilans de district adaptés et des objets libres représentés par `SimpleItem`. La branche séparée [matrix_simple_free_items](https://github.com/vapopescu/FactoryPlanner/tree/7bca5b30b0da25f82a4b4c29e8a9238fea6a9cd2) constitue une référence plus petite pour ce dernier changement.

Cependant, cette source utilise encore `TLProduct`, `matrix_engine.lua` et une configuration de solveur portée par `Factory`. La 2.1.18 utilise `FactoryItem`, `gaussian_engine.lua`, des coefficients communs et une configuration par `Floor`. **L’adaptation doit porter sur les idées et changements ciblés, pas sur une fusion globale ou un rebase aveugle de cette ancienne branche.**

### Reproductions ciblées et risques de cette branche

| Niveau de preuve | Constat | Conséquence |
| --- | --- | --- |
| **Reproduit hors jeu** | Avec un effet −0,1, la fonction originale renvoie une map vide, de somme 0. | Le chemin négatif est absent. Il pourrait supprimer toute production dans une configuration qui autorise cet effet. |
| **Reproduit hors jeu** | Avec un effet +2 et `next_probability = 1`, elle renvoie une probabilité négative, bien que la somme reste 1. | La somme seule n’est pas un invariant suffisant ; les effets extrêmes doivent être résolus par le moteur. |
| **Constaté dans le code** | `affected_by_quality` n’est pas conservé et la distribution est appliquée aux produits de type item sans cette condition. | Des produits censés ignorer le tirage pourraient changer de qualité. |
| **Constaté dans le code** | Le calcul manuel ne reçoit pas la force ; le déplacement de qualité utilise l’ID trié des prototypes. | Il ne reproduit pas les restrictions de recherche et ne garantit pas le respect de chaines de qualité personnalisées. |
| **Constaté dans le code** | `Recipe:build_items()` compense encore les objets par nom avant leur distribution. | Un objet recyclé vers lui-même peut disparaitre du bilan au lieu de devenir un flux entre qualités. |
| **Constaté dans le code** | Le sélecteur de recettes laisse un travail explicite à faire pour le filtrage par qualité. | Une recette proposée ne garantit pas qu’elle produit ou consomme le flux choisi. |
| **Limite de vérification** | La comparaison depuis sa base commune n’ajoute pas de tests sous `tests/`. La branche n’a pas été chargée dans Factorio. | Aucune conclusion sur sa stabilité globale ou sa compatibilité avec la 2.1.18. |

Les deux cas de contrôle du petit diagnostic — effet nul et effet +0,1 sur une chaine synthétique à deux qualités — donnent une somme 1 sans valeur négative. Ils ne valident pas les autres règles. Le problème de forte valeur ne concerne pas les modules vanilla ordinaires seuls ; il reste pertinent pour les effets de mods que l’API autorise.

### Changements ouverts qui recouvrent nos fichiers

| PR ouverte | État / périmètre | Risque de recouvrement |
| --- | --- | --- |
| [#919](https://github.com/ClaudeMetz/FactoryPlanner/pull/919) | Calcul par entrées : partie solveurs, interface et backend restant à relier selon la description. | `solver.lua`, `structures.lua`, les trois moteurs. |
| [#916](https://github.com/ClaudeMetz/FactoryPlanner/pull/916), [#917](https://github.com/ClaudeMetz/FactoryPlanner/pull/917) | Configuration Simplex : interface puis calcul des poids. Elles représentent des travaux liés, pas deux solutions indépendantes terminées. | `Floor`, migrations, actions et barre du solveur ; les poids devront identifier une qualité précise. |
| [#822](https://github.com/ClaudeMetz/FactoryPlanner/pull/822) | Brouillon de tri topologique, volontairement différé par le mainteneur. | Ordre des lignes et relations produits/ingrédients ; ce n’est pas un solveur global de boucles. |
| [#897](https://github.com/ClaudeMetz/FactoryPlanner/pull/897) | Compatibilité avec les lieux. | Générateur et modèle des lignes. |
| [#900](https://github.com/ClaudeMetz/FactoryPlanner/pull/900) | Cultures de Maraxsis et tests avec liste de mods par suite. | Recettes synthétiques et infrastructure de tests : piste utile pour activer réellement le mod quality dans les essais. |

Il n’y a pas de PR dédiée à la qualité dans cet inventaire des PR ouvertes. Cela ne signifie pas qu’aucun travail privé ou non publié n’existe.

## 5. Choix de conception

### Trois approches possibles

| Approche | Avantage | Limite / choix |
| --- | --- | --- |
| **Identité de flux enrichie, prototypes communs** | Peu de duplication ; suit les modèles actuels et les prérequis déjà intégrés. | **Recommandée.** Étendre les identités et adapter les parcours qui les perdent. |
| Prototypes virtuels et recettes multipliés par qualité | Peut donner l’apparence de produits ordinaires distincts. | Duplique les index et catégories, complique les vrais noms Factorio, les API et les migrations. Le code reste à adapter ; aucun gain démontré. |
| Second calculateur réservé à la qualité | Isole certains essais. | Introduit deux modèles et deux sources de vérité, puis impose leur synchronisation. Déconseillée pour la fonctionnalité intégrée demandée. |

Le travail public confirme la pertinence de la première option. L’architecture récente permet de la simplifier : un adaptateur de qualité et un parcours commun des coefficients, sans seconde famille de solveurs.

### Contrats proposés

- Un flux solide a une identité `(type, nom réel, qualité)` ; un fluide conserve `(type, nom avec température)` ; un pseudo-flux d’énergie, de ressource ou de recherche ne reçoit pas une qualité d’objet artificielle.
- `quality_proto` suit la convention du projet sur les objets persistants ; les données légères du solveur portent le nom de qualité. Une qualité absente dans un ancien plan signifie normal pour un objet solide. Cette règle de migration ne s’applique pas à une qualité explicitement demandée mais disparue.
- `structures.pack_item()` et `unpack_item()` restent le point de codage canonique. Le codage doit être réversible et compatible avec les noms autorisés ; vérifier ces contraintes avant de choisir le séparateur définitif.
- Conserver les entrées originales de produits, ou leur index stable et leurs métadonnées de qualité, jusqu’au calcul de leurs sorties. Les fusionner uniquement après résolution vers des flux identiques. Le compte d’emplacements de produits d’une machine reste fondé sur les produits de recette, pas sur le nombre de qualités attendues.
- Transformer les ingrédients et produits bruts en flux qualifiés, appliquer les effets et règles nécessaires, puis réduire les entrées/sorties de même identité. Le déplacement de cette réduction doit préserver les calculs actuels de catalyseurs et de productivité, notamment `proddable_amount`.
- Les objectifs, priorités, objets libres, diagnostics et bilans de district portent cette identité complète. Le nom du prototype partagé n’est jamais réécrit pour encoder une qualité.

### Calcul linéaire et choix du solveur

Pour chaque ligne `l` configurée, le générateur commun fournit un coefficient de production `O[i,l]` et un coefficient de consommation `I[i,l]` pour chaque flux `i`. Pour un nombre de machines `x[l]`, le bilan est :

`Σ_l (O[i,l] − I[i,l]) × x[l] + import[i] − export[i] = demande[i]`.

Cette équation est une proposition de modèle moyen, pas une mesure. La recette et les modules sont fixes ; le solveur détermine les machines et les échanges, sans choisir à chaque fabrication une qualité d’ingrédient interchangeable.

| Solveur | Rôle conservé | Adaptation et limite |
| --- | --- | --- |
| Séquentiel | Chaines ordonnées, demandes et consommation de surplus. | **Extension ultérieure.** Utiliser les bonnes clés et coefficients. Il reste dépendant de l’ordre et ne devient pas un solveur de boucles simultanées. |
| Gaussien | Équilibrage exact des flux dans une configuration définie. | **Deuxième moteur proposé.** Objets libres et diagnostics par qualité, contraintes cohérentes, avertissement si résultat invalide ou configuration insuffisante. |
| Simplex | Plusieurs voies, surplus et boucles avec contraintes de non-négativité. | **Première livraison.** Exploiter les coefficients communs ; vérifier les importations possibles d’intermédiaires et la priorité des objectifs. Réutiliser les poids amont lorsqu’ils seront stabilisés. |

**Un équilibre mathématique peut importer un intermédiaire de qualité au lieu de le produire.** Toute importation doit être visible par qualité. Les scénarios où l’utilisateur exige de n’utiliser que ses sous-produits doivent disposer d’une contrainte explicite d’absence d’importation du flux concerné. Une pénalité de cout, même forte, n’est pas équivalente à cette interdiction.

La 2.1.18 résout les sous-étages puis les présente au parent comme des lignes proportionnelles à leur recette principale. Préserver ce contrat permet de transporter la qualité entre étages ; cela ne garantit pas l’optimum d’une boucle répartie entre plusieurs sous-étages. Tester d’abord les boucles sur un même étage matriciel, les transferts entre étages et les solutions internes uniques. Les couplages nécessitant de recalculer simultanément plusieurs sous-étages doivent être identifiés explicitement, puis traités séparément si le besoin l’exige.

## 6. Couverture des étapes particulières

| Étape | Traitement à prévoir |
| --- | --- |
| Recettes réelles et recyclage | Qualité configurée, produits multiples, rendements probabilistes et portions exclues de productivité. Utiliser les vrais prototypes et leurs fonctions. |
| Extraction | Recette synthétique basée sur le gisement : qualité de départ et comportement des produits à vérifier dans le moteur. Ne pas appliquer à une ressource abstraite la qualité des minerais produits. |
| Production depuis fluides | Ingrédients fluides sans qualité ; conserver `can_set_quality` et la possibilité de tirage qualité sur les solides sortants. |
| Cultures et décomposition | Qualité des graines/récoltes et des objets décomposés, règles `spoil_quality_*`, durée de conservation par qualité d’objet. Distinguer la qualité du contenant de celle de l’objet. |
| Carburants et résidus | Consommation par qualité choisie ; résidus et caractéristiques du carburant à vérifier contre les API et le moteur. Ne pas supposer automatiquement que le résidu hérite de tout. |
| Recherche | Consommation de paquets de qualité avec capacité/durabilité correspondante ; pas de « recherche rare » créée comme produit solide. Le mélange de qualités par paquet exige une configuration explicite si proposé. |
| Fusée / lancement | Séparer fabrication des éléments et lancement synthétique ; ne pas ajouter des qualités à une capacité de lancement abstraite. Vérifier les règles de produits des mods. |
| Énergie, chaleur, émissions | Maintenir les pseudo-flux existants sans qualité, avec les caractéristiques de la machine qui peuvent déjà en dépendre. |

Ces cas appartiennent à l’analyse de compatibilité. Ils n’autorisent pas l’invention d’un comportement générique quand l’API d’une recette synthétique diffère de celle d’une recette réelle.

## 7. Interface, persistance et essais

Trois présentations possibles des sorties : **cellules distinctes par qualité**, **cellule groupée avec détail interactif**, ou **sous-lignes par qualité**. La première est la recommandation initiale : chaque cellule conserve les actions existantes et la qualité du flux est immédiatement vérifiable. Le regroupement proposé dans #576 pourrait améliorer la densité ensuite, mais il demande un choix explicite du flux pour agir ; un simple total sans qualité serait trompeur. Les sous-lignes augmenteraient beaucoup la hauteur.

Avant tout code d’interface important, préparer un cas calculé et une maquette comparant les deux premières options dans les conventions visuelles Factorio/FP. La qualité de recette doit être sélectionnable et modifiable après l’ajout de la ligne. Un clic sur un sous-produit de qualité doit ouvrir un choix de recettes consommatrices de cette qualité, en héritant de ce contexte.

Les sauvegardes, exports, importations anciennes, duplication, presse-papier, échanges distants, priorités et configurations de solveurs doivent tous conserver les qualités. Une qualité disparue rend la configuration explicitement invalide ou demande une réparation consciente ; elle ne doit pas être rétrogradée silencieusement.

Le lanceur `tests/run.sh` de la 2.1.18 **désactive `quality` et `space-age`**. Son test de générateur `quality.lua` utilise des qualités synthétiques pour les équipements. Les tests actuels ne prouvent donc pas le calcul demandé. Prévoir une liste de mods par suite, à rapprocher de #900, et des tests de flux et de solveurs avec quality effectivement actif. La CI utilise des machines `self-hosted` : sa disponibilité sur le fork personnel n’est pas vérifiée.

Enfin, certains seuils existants masquent des petits débits ou retirent des petits bilans (`margin_of_error = 1e-6`, vues et districts). Vérifier des sorties de probabilité faible sans changer globalement les tolérances par intuition. Mesurer dans Factorio, avec plusieurs tailles de plans et qualités réellement présentes ; séparer temps de génération, résolution et rendu. Aucune estimation de gain ou de cout de performance n’est avancée ici.

## 8. Conclusion opérationnelle

La base dédiée 2.1.18 est adaptée. Les travaux publics fournissent une référence utile et évitent de repartir sans contexte, mais leur adaptation et leur validation sont indispensables. Les premiers points à résoudre sont les règles natives des sorties, les produits conservés avant compensation et l’identité des flux. **Le Simplex et ses contraintes suivent pour la première livraison** ; l’interface vient après des résultats calculés et une maquette validée. Gaussien puis séquentiel pourront être adaptés séparément.

Le [plan détaillé](02-plan-qualite.md) organise ces dépendances et définit les critères d’acceptation. Discord pourra compléter les idées connues, mais sa consultation n’est pas un prérequis à ce plan.
