# Qualité dans Helmod, YAFC et les autres calculateurs

**Oui : Helmod, YAFC Community Edition, Foreman2, FactorioLab et Upcycle représentent des flux de plusieurs qualités et les transmettent à leur solveur.** Leur support dépasse les caractéristiques des machines. Les sources examinées confortent une première livraison avec le **Simplex actuel de Factory Planner**, sans remplacement du moteur numérique.

Les références les plus utiles sont **Helmod pour l’intégration dans un mod Lua**, **YAFC pour les identités et contraintes de flux**, et **Upcycle pour fermer les importations et traiter le recyclage**. Les distributions de probabilités demandent davantage de prudence : un support de la qualité ne garantit pas toutes les règles de Factorio 2.1 ni tous les mods.

## Méthode et périmètre

Examen effectué le **12 octobre 2026** : cinq dépôts publics consultés dans des clones temporaires sous `/private/tmp`, avec lecture des parcours de coefficients, identités, construction du problème et résolution. Les README, journaux de versions et tickets cités ont complété cette lecture. Les liens de code pointent vers les commits inspectés pour rendre l’analyse reproductible.

**Aucun outil ou mod installé, aucun logiciel exécuté, aucun test de ces projets lancé.** Les conclusions de support ci-dessous sont établies par le code ; elles ne constituent ni une validation en jeu ni un comparatif de performances. La sélection vise les projets demandés et des références pertinentes de recyclage ; elle n’est pas un recensement exhaustif de tous les calculateurs.

| Projet | Source inspectée | Publication et précision |
| --- | --- | --- |
| [Helmod](https://github.com/Helfima/helmod) | `experimental`, `ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2`, 9 octobre 2026 ; manifeste **2.3.4**, Factorio **2.1**. | Le [Mod Portal](https://mods.factorio.com/mod/helmod) annonçait **2.3.5**, publiée le 12 octobre. La 2.3.5 n’a pas été inspectée ; le tag public trouvé le plus récent était 2.3.4. `master` et `dev` étaient plus anciens : ne pas les prendre pour la source courante. |
| [YAFC Community Edition](https://github.com/Yafc-CE/yafc-ce) | `139fcf6b1b67b3b33fc6bec9902af9e426ecc12e`, 20 juillet 2026. | Dernière publication relevée : [**2.20.0**](https://github.com/Yafc-CE/yafc-ce/releases/tag/v2.20.0), 18 juillet ; son journal annonce Factorio 2.1. Le commit inspecté est postérieur à cette publication. |
| [Foreman2](https://github.com/DanielKote/Foreman2) | `f3dcc54805b3a49a7248a18ec3299a5235889d5d`, 23 mai 2026. | Dernière publication relevée : [**2.4.0**](https://github.com/DanielKote/Foreman2/releases/tag/v2.4.0), 21 mai. Le commit inspecté est postérieur à cette publication ; sa compatibilité complète 2.1 n’est pas établie ici. |
| [FactorioLab](https://github.com/factoriolab/factoriolab) | `08ff58b11de5b619b9bf088cf81171ca418721da`, 30 septembre 2026. | Analyse du dépôt, sans attribution d’un numéro de version du site déployé. |
| [Upcycle](https://github.com/scottmsul/upcycle) | `bf42019913cf1387b4a69a8030db9a6ff92e4ef4`, 9 juillet 2026. | Analyse du dépôt ; le fichier de données utilisé est `spaceAge2.0.55.js`. |

Pour YAFC, la référence choisie est délibérément **Community Edition** : le [README du dépôt original](https://github.com/ShadowTheAge/yafc) renvoie au développement communautaire. CE est un fork poursuivi avec l’accord de l’auteur, selon son README. Les résultats de cette analyse ne doivent pas être attribués indistinctement à toutes les anciennes versions de YAFC.

## Comparaison fonctionnelle

| Outil | Modules → coproduits de qualité | Réemploi et équilibrage | Moteur inspecté | Apport principal à FP |
| --- | --- | --- | --- | --- |
| **Helmod** | Oui, produits répartis par qualité avant la matrice. | Clés qualifiées partagées entre produits et ingrédients. | Moteurs matriciels **algébrique et Simplex**, avec une construction commune. | Adaptation Lua proche du domaine FP ; qualité propre à la recette. |
| **YAFC CE** | Oui, débits attendus par qualité. | Contraintes sur les flux explicitement liés ; recyclage représentable avec les recettes correspondantes. | Programmation linéaire **OR-Tools / GLOP**. | Références qualifiées, contraintes exactes ou autorisant excédent/déficit, liens locaux. |
| **Foreman2** | Oui, sorties multiples du nœud recette. | Connexions portant l’objet et sa qualité ; contraintes de débits. | Programmation linéaire **OR-Tools / GLOP**. | Identité complète des connexions ; déficits et surplus séparés. |
| **FactorioLab** | Oui, variantes d’objets/recettes et répartition des sorties. | Bilans linéaires sur leurs IDs distincts. | **GLPK**, via `glpk-ts`. | Coefficients calculés avant résolution ; entrées, surplus et besoins non productibles distincts. |
| **Upcycle** | Oui, variantes de recettes et de combinaisons de modules. | Bilans par objet/qualité, cycles de recyclage, entrées et sorties autorisées. | **GLPK**, via `glpk.js`. | Importations explicites ; choix de permettre ou consommer les coproduits. |

« Représentable » signifie que les variables et contraintes portent ces flux dans le code. Cela ne prouve pas la justesse de toutes les recettes particulières ni des réglages de tolérance.

## 1. Helmod : la référence Lua la plus proche

Le parcours est concret :

1. `RecipePrototype:getQualityIngredients` résout les qualités consommées. Pour une vraie recette, il appelle `get_ingredient_quality` avec l’indice original et la qualité configurée.
2. `getQualityProducts` résout la qualité initiale avec `get_product_quality`, puis produit des entrées distinctes et leur probabilité lorsque l’effet qualité est positif.
3. `Product:getAmount` applique cette probabilité au débit ; `getTableKey` distingue un objet normal d’un objet de qualité supérieure. Les fluides conservent leurs clés de température.
4. `SolverLinkedMatrix` récupère ces produits/ingrédients, puis utilise leurs clés dans le bilan. `ModelCompute` sélectionne le moteur algébrique ou Simplex.

Sources : [qualités de produits et ingrédients](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/model/RecipePrototype.lua#L400), [identité et quantité](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/model/Product.lua#L38), [construction matricielle](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/math/SolverLinkedMatrix.lua#L503), [sélection du moteur](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/data/ModelCompute.lua#L814).

**À reprendre :** des références qualifiées dans le bilan, une qualité de recette indépendante de celle de la machine et des coefficients communs aux moteurs. Le panneau de qualité et les actions de duplication de recette sont des références d’interaction à comparer aux conventions FP, sans transposer toute leur interface.

**À vérifier avant toute reprise du calcul :** Helmod recalcule manuellement les probabilités dans `computeQualityProbability` et `computeNextQualityProbability`. Ce parcours utilise `chain_probability`, une borne maximale et le traitement d’un effet positif ; il n’appelle pas `get_roll_chances`. Son entrée ne reçoit pas la force. La source inspectée ne suffit donc pas à établir la conformité des effets négatifs, de tous les déblocages ou de `affected_by_quality=false`.

Autre risque statique : `getProducts` regroupe des résultats avant leur traitement de qualité et conserve un indice de produit. Des résultats du même nom avec des règles différentes demandent une vérification ciblée. Ce point n’est pas un beugue reproduit. Références : [regroupement](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/model/RecipePrototype.lua#L296), [probabilités](https://github.com/Helfima/helmod/blob/ecd1442955d2b6fc9e18aac9e0c6a6ac46511aa2/src/data/ModelCompute.lua#L1154).

Le support dans un moteur algébrique montre que la qualité n’impose pas en soi le Simplex. Il ne résout pas les questions spécifiques du Gaussien de FP : objets libres, solutions négatives et diagnostics. Le choix Simplex demeure fondé sur notre besoin de surplus et de boucles, pas sur une impossibilité mathématique des autres moteurs.

## 2. YAFC CE : identités, liens et limites d’ergonomie

YAFC conserve l’objet de base et l’associe à une qualité dans `IObjectWithQuality<T>`. `ObjectWithQuality` crée/cache ces références ; la qualité ne devient pas un nouveau nom de prototype Factorio. Les produits calculés et liens de bilan utilisent la même identité. Référence : [références qualifiées](https://github.com/Yafc-CE/yafc-ce/blob/139fcf6b1b67b3b33fc6bec9902af9e426ecc12e/Yafc.Model/Data/DataClasses.cs#L951).

`BuildProducts` calcule les quantités moyennes et probabilités cumulées, puis les transforme en probabilités de chaque qualité exacte. `ProductsForSolver` expose les mêmes coefficients sans multiplier par le débit de ligne encore inconnu. Les fluides et le pseudo-flux de science suivent un parcours particulier. Référence : [coefficients qualifiés](https://github.com/Yafc-CE/yafc-ce/blob/139fcf6b1b67b3b33fc6bec9902af9e426ecc12e/Yafc.Model/Model/ProductionTableContent.cs#L535).

Le problème linéaire contient une variable non négative par recette et une contrainte par **lien d’objet qualifié**. Selon le mode, le bilan est une égalité, autorise la surproduction ou autorise la surconsommation. Les objets sans lien restent affichables, mais ne sont pas équilibrés automatiquement. Cette différence est explicite dans le README et dans `ProductionTable.Solve`. Sources : [construction des contraintes](https://github.com/Yafc-CE/yafc-ce/blob/139fcf6b1b67b3b33fc6bec9902af9e426ecc12e/Yafc.Model/Model/ProductionTable.cs#L480), [GLOP](https://github.com/Yafc-CE/yafc-ce/blob/139fcf6b1b67b3b33fc6bec9902af9e426ecc12e/Yafc.Model/Data/DataUtils.cs#L245).

**À reprendre :** l’identité partagée, le sens explicite des contraintes, et l’absence de compensation entre qualités. Les liens locaux de tableaux imbriqués fournissent une comparaison utile pour les frontières de sous-étages. Le solveur YAFC rassemble les recettes de la hiérarchie dans un même problème ; ce n’est pas le contrat actuel d’étages proportionnels de FP. Copier ce mécanisme serait une modification architecturale distincte.

**Adaptation 2.1 réellement présente :** le désérialiseur distingue les anciennes probabilités de `next_probability` et le nouveau `chain_probability`. **Limite observée :** les parcours de produits/ingrédients examinés partent de la qualité de recette, sans retrouver le traitement de `quality_min`, `quality_max`, `quality_change` et `affected_by_quality` dans les sources modèle/parseur inspectées. C’est une limite statique, pas une preuve d’échec de toute recette modifiée. Référence : [désérialisation des qualités](https://github.com/Yafc-CE/yafc-ce/blob/139fcf6b1b67b3b33fc6bec9902af9e426ecc12e/Yafc.Parser/Data/FactorioDataDeserializer_RecipeAndTechnology.cs#L89).

Deux tickets ouverts sont particulièrement utiles :

- [**#472 — Improve experience when building upcycling pages**](https://github.com/Yafc-CE/yafc-ce/issues/472) : préparer les variantes de recettes, modules et liens est fastidieux. La discussion distingue demander une sortie légendaire, ajouter une recette de qualité donnée et choisir automatiquement les modules optimaux. Des modèles de modules automatiques ont réduit une partie du travail ; ils ne garantissent pas la production de la qualité demandée. Pour FP, une action sur un coproduit doit préserver sa qualité et rendre explicite la configuration de recette proposée.
- [**#522 — Update quality for recent changes**](https://github.com/Yafc-CE/yafc-ce/issues/522) : propriétés récentes des effets de qualité sur les équipements encore à compléter. Ce ticket concerne surtout les caractéristiques des machines et équipements ; il ne prouve pas l’absence des flux qualifiés, déjà présents dans le code.

Le premier ticket illustre une frontière de périmètre : **équilibrer une configuration choisie** et **trouver la meilleure combinaison de modules** sont deux problèmes distincts. Le besoin actuel de FP porte sur le premier.

## 3. Foreman2 : qualité portée par les connexions

`ItemQualityPair` participe aux clés, comparaisons et connexions du graphe. Chaque `RecipeNode` expose des débits d’entrée et de sortie pour ces paires ; son calcul distribue les solides vers les qualités suivantes en conservant les fluides séparément. Le moteur établit ensuite les ratios de connexions avec GLOP. Sources : [paires qualifiées](https://github.com/DanielKote/Foreman2/blob/f3dcc54805b3a49a7248a18ec3299a5235889d5d/Foreman/Models/QualityPairs.cs), [distribution des sorties](https://github.com/DanielKote/Foreman2/blob/f3dcc54805b3a49a7248a18ec3299a5235889d5d/Foreman/Models/Nodes/RecipeNode.cs#L275), [contraintes](https://github.com/DanielKote/Foreman2/blob/f3dcc54805b3a49a7248a18ec3299a5235889d5d/Foreman/Models/Solver/ProductionSolver.cs), [GLOP](https://github.com/DanielKote/Foreman2/blob/f3dcc54805b3a49a7248a18ec3299a5235889d5d/Foreman/Models/Solver/GoogleSolver.cs#L19).

**À reprendre :** une connexion ne peut pas satisfaire un besoin d’une autre qualité ; surplus et écarts aux objectifs ont leurs propres variables. **À adapter :** des variables d’erreur pénalisées permettent une solution partielle. FP doit alors afficher l’objectif insatisfait, même si le problème numérique a trouvé une solution optimale avec un déficit.

**Limite 2.1 :** le modèle inspecté expose `NextProbability`, sans probabilité de chaine séparée ; le calcul suit ce modèle. Le support des flux de qualité est confirmé, mais la conformité à toutes les évolutions 2.1 n’est pas établie. Source : [modèle de qualité](https://github.com/DanielKote/Foreman2/blob/f3dcc54805b3a49a7248a18ec3299a5235889d5d/Foreman/DataCaching/DataTypes/Quality.cs).

Son interface de graphe ne constitue pas une raison de transformer la table de FP : l’apport transférable est l’identité des flux et leur diagnostic.

## 4. FactorioLab : qualités converties en bilans ordinaires

FactorioLab génère des variantes d’objets et recettes avec des IDs distincts, puis distribue les sorties avant d’envoyer le problème à GLPK. Le moteur manipule alors les qualités comme des objets différents ; il n’a pas besoin d’un algorithme spécial « qualité ». Il distingue notamment entrées, surplus et objets non productibles dans son modèle et ses résultats. Sources : [variantes](https://github.com/factoriolab/factoriolab/blob/08ff58b11de5b619b9bf088cf81171ca418721da/src/state/settings/settings-store.ts#L550), [répartition](https://github.com/factoriolab/factoriolab/blob/08ff58b11de5b619b9bf088cf81171ca418721da/src/state/adjustment.ts#L385), [problème linéaire](https://github.com/factoriolab/factoriolab/blob/08ff58b11de5b619b9bf088cf81171ca418721da/src/solver/solver.ts#L353).

**À reprendre :** séparation entre coefficients et résolution, diagnostics distincts, réduction des entrées/sorties après leur transformation. **À laisser dans ce projet :** duplication de toutes les variantes dans le jeu de données ; les modèles persistants de FP permettent une modification plus ciblée par références qualifiées.

**Limite importante :** la distribution inspectée utilise un facteur fixe `1/10` pour les sauts suivants. Des tests de répartition et d’exclusion des fluides existent, mais n’ont pas été exécutés ici. Le ticket ouvert [**#1895 — Support various missing Factorio data properties**](https://github.com/factoriolab/factoriolab/issues/1895) demande notamment la prise en compte des propriétés de probabilités des qualités et de la science de qualité. Le fonctionnement des cas vanilla ne suffit donc pas à garantir les chaines modifiées. Référence : [tests de coefficients](https://github.com/factoriolab/factoriolab/blob/08ff58b11de5b619b9bf088cf81171ca418721da/src/state/adjustment.spec.ts#L712).

## 5. Upcycle : fermer les flux et optimiser le recyclage

Cet outil spécialisé va plus loin que notre périmètre : il énumère des configurations de recettes, qualités d’ingrédients et mélanges de modules, puis cherche une combinaison de cout minimal avec GLPK. Chaque couple objet/qualité reçoit son bilan. Les variables d’apport externe sont construites à partir des entrées autorisées ; les variables de sortie de coproduits dépendent de l’option `allow_byproducts`. Sources : [construction et résolution](https://github.com/scottmsul/upcycle/blob/bf42019913cf1387b4a69a8030db9a6ff92e4ef4/src/solver.js), [identité des objets](https://github.com/scottmsul/upcycle/blob/bf42019913cf1387b4a69a8030db9a6ff92e4ef4/src/distinctItem.js), [usage](https://github.com/scottmsul/upcycle/blob/bf42019913cf1387b4a69a8030db9a6ff92e4ef4/README.md).

**Idée prioritaire pour FP :** un intermédiaire rare fermé ne possède pas d’apport externe autorisé. Une simple augmentation de son prix ne remplace pas cette contrainte. Les sorties normales peuvent être exportées, ou doivent être consommées/recyclées si l’utilisateur ferme aussi ce bilan. Cette politique est distincte des probabilités de production.

**À laisser pour plus tard :** recherche automatique du meilleur mélange de modules et de toutes les variantes de recettes. Pour le besoin demandé, les réglages des lignes sont choisis par l’utilisateur ; le solveur calcule leurs débits et quantités de machines.

**Limite :** données Space Age 2.0.55, probabilités et facteurs d’équipement fixes dans `calc.js`. L’outil est une bonne référence du problème d’optimisation et de sa fermeture, pas un oracle générique de Factorio 2.1 avec des mods. Sources : [données utilisées](https://github.com/scottmsul/upcycle/blob/bf42019913cf1387b4a69a8030db9a6ff92e4ef4/src/data.js), [hypothèses numériques](https://github.com/scottmsul/upcycle/blob/bf42019913cf1387b4a69a8030db9a6ff92e4ef4/src/calc.js).

## Conséquences pour notre plan

La difficulté centrale reste de construire les **bons coefficients et contraintes par qualité**, puis de conserver leur identité dans les objectifs, résultats, sous-étages et actions. Le nombre de sorties de qualité augmente le problème linéaire ; il ne rend pas automatiquement le calcul non linéaire lorsque modules et recettes sont fixés.

| Lot FP | Décision renforcée | Référence utile |
| --- | --- | --- |
| **A — Oracle** | Vérifier règles 2.1 et recettes particulières contre le moteur ; éviter de copier des probabilités historiques. | Différences Helmod / YAFC / FactorioLab / Upcycle. |
| **B — Identité** | Prototype partagé + qualité dans la référence, même identité à toutes les frontières. | YAFC et Foreman2. |
| **C — Coefficients** | Distribution commune avant résolution ; réduction seulement après résolution des qualités. | Helmod, YAFC et FactorioLab. |
| **D — Contraintes** | Fermer explicitement les intermédiaires ; distinguer importation autorisée, déficit et exportation. | YAFC, Foreman2 et Upcycle. |
| **E — Étages** | Garder les cycles sur un étage pour la première livraison si nécessaire ; résolution globale distincte. | Hiérarchie YAFC différente du contrat FP. |
| **F — Actions** | Préserver la qualité demandée et montrer les sorties obtenues ; ne pas promettre une optimisation automatique des modules. | Ticket YAFC #472. |
| **H — Validation** | Vérifier petits débits, tolérances et diagnostics d’impossibilité avec des solutions de référence. | Solutions partielles Foreman2 et faibles probabilités. |

**Choix maintenu : Simplex FP d’abord ; Gaussien ensuite ; séquentiel en dernier.** Helmod confirme qu’un moteur algébrique peut porter la qualité. Les autres projets montrent l’intérêt d’un problème linéaire avec contraintes de non-négativité et de surplus. Aucun de ces examens ne démontre qu’un remplacement du Simplex de FP serait plus simple, plus rapide ou plus juste.

Le [plan d’implémentation](02-plan-qualite.md) intègre ces apports. Les contrôles du moteur et de son interface restent à réaliser au cours des lots A–H ; ce rapport n’annonce pas la fonctionnalité comme implémentée.
