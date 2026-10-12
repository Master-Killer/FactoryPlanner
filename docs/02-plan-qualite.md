# Plan d’implémentation du support complet de la qualité

Ce plan couvre les chaines où l’utilisateur place des modules de qualité sur les étapes compatibles, récupère leurs sorties par qualité et les consomme dans d’autres étapes pour équilibrer sa production. Les étapes intermédiaires sont des jalons techniques ; un affichage de sorties sans leur consommation et leur équilibrage ne constitue pas la livraison finale.

**Première livraison : support qualité du Simplex uniquement.** L’utilisateur a accepté qu’un seul solveur soit pris en charge au début. L’adaptation du Gaussien puis du séquentiel est séparée en un lot I et n’est pas un prérequis à cette première livraison. Les lots A–H doivent cependant déjà permettre le réemploi et l’équilibrage complets des flux sur le périmètre Simplex annoncé.

**Critère obligatoire confirmé : minage avec modules de qualité.** La première livraison doit produire des minerais qualifiés, permettre leur consommation dans les recettes suivantes et équilibrer ces flux avec Simplex. L’extraction ne peut pas être exclue du périmètre ni remplacée par un simple diagnostic. Ses coefficients doivent être confrontés à des foreuses réelles.

Base : **Factory Planner 2.1.18**, branche **`feature/quality`**, copie dédiée **`/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality`**. Les anciennes copies sont conservées. Le travail public de `vapopescu` est consulté comme référence, sans fusion automatique. Voir [l’analyse et les preuves](01-analyse-qualite.md).

La [comparaison avec Helmod, YAFC CE, Foreman2, FactorioLab et Upcycle](04-autres-solveurs-qualite.md) confirme des flux qualifiés dans leurs problèmes matriciels ou linéaires. Elle renforce le choix de références d’objets qualifiées, de coefficients communs et de contraintes explicites. Leurs probabilités ne sont pas reprises comme oracle de Factorio 2.1.

## 1. Décisions proposées et limites assumées

| Sujet | Choix proposé | Motif |
| --- | --- | --- |
| Architecture | Un seul modèle de flux et les trois solveurs actuels. | Conserver la structure récente, éviter deux calculs divergents. |
| Données | Prototypes partagés ; qualité sur les références d’objets solides et sur les recettes configurées. | Le nom réel reste utilisable dans les API, les filtres et les plans. |
| Probabilités | `LuaQualityPrototype.get_roll_chances`, déjà disponible dans l’API 2.1.20. | Respect des mods, limites, chaines et déblocages ; moins de code mathématique dupliqué. |
| Coefficients | Résolution commune avant l’appel aux moteurs. | Même distribution et même bilan pour tous les solveurs. |
| Boucles | Solveur matriciel pour les boucles de recyclage. | Le séquentiel conserve ses propriétés d’ordre ; ne pas lui attribuer un équilibrage simultané qu’il n’a pas. |
| Premier moteur | Simplex actuel de Factory Planner. | Les surplus, non-négativité et boucles correspondent directement au besoin ; voir le [comparatif sw-rates](03-sw-rates-et-choix-du-solveur.md). |
| Importations | Toujours visibles par qualité ; interdiction explicite quand un intermédiaire doit provenir exclusivement de la chaine. | Une pénalité économique ne garantit pas l’absence d’importation. |
| UI initiale | Cellules distinctes, badges de qualité, sélecteur de qualité de recette. | Actions précises et logique testable ; comparer à un affichage groupé avant implémentation de l’interface. |
| Planification future | Deux comportements à présenter clairement : qualités réellement débloquées, ou hypothèse explicite de toutes qualités débloquées. | Ne pas mélanger la visibilité d’une recette non recherchée et les probabilités utilisées pour calculer sa production. |
| Sauvegardes | Absence ancienne = normal ; qualité explicite disparue = invalide/réparation explicite. | Préserver le sens du plan et éviter une conversion silencieuse. |
| Optimisation | Calcul des machines et flux pour une configuration choisie. | Le choix automatique des modules/recettes et les contraintes de machines entières restent hors de ce besoin. |

Deux solutions alternatives ont été examinées : multiplier les prototypes par qualité, ou ajouter un calculateur séparé. Elles augmentent la duplication et les parcours de migration sans bénéfice établi. La solution retenue est l’évolution ciblée du modèle actuel.

Le calcul représente des débits moyens. Les producteurs de secours commandés par circuits, tailles de buffers et probabilités de blocage ne sont pas implicitement simulés. Les cycles répartis entre sous-étages peuvent dépasser le contrat actuel d’étages proportionnels : le jalon E en précise le traitement et les limites.

## 2. Dépendances et ordre de réalisation

```mermaid
flowchart TD
  A[A — Oracle moteur et cas de référence] --> B[B — Identité, modèles et migrations]
  B --> C[C — Coefficients communs par qualité]
  C --> D[D — Solveurs et contraintes]
  D --> E[E — Étages et étapes particulières]
  C --> F[F — Maquette puis interface]
  B --> G[G — Échanges, plans et actions]
  E --> H[H — Validation complète]
  F --> H
  G --> H
```

Cet ordre ne demande pas de délégation parallèle. Les contrats de données doivent être stables avant l’interface et les adaptations d’échanges. Les changements de modèles et de coefficients seront commités séparément pour faciliter les comparaisons et les corrections.

### A — Fixer l’oracle moteur et les références

**Objectif :** établir les règles exactes sans commencer par une formule supposée correcte.

1. Choisir et documenter une version Factorio 2.1 compatible, avec quality actif ; distinguer la base minimale 2.1.20 de la version exécutée pour les essais.
2. Préparer des recettes simples aux rendements calculables et des variantes de produits : qualité fixe, décalage, bornes, `affected_by_quality=false`, résultats multiples du même nom, portion non productive et résultat probabiliste.
3. Comparer le comportement d’entités réelles avec la composition proposée de `get_roll_chances`, `get_ingredient_quality` et `get_product_quality`. Les entités doivent être créées dans une carte d’essai dédiée, avec données de sortie relevées et paramètres reproductibles.
4. Vérifier l’ordre du tirage et des transformations de produit, les bonus de productivité, la plus haute qualité accessible, les recherches non débloquées et les chaines personnalisées. Les écarts deviennent des cas de test avant toute correction.
5. Établir une base de non-régression sans qualité pour les trois solveurs, les catalyseurs, les températures, l’énergie et les sous-étages. La validation des plans de qualité porte d’abord sur Simplex. L’infrastructure actuelle ne couvre pas à elle seule toutes ces combinaisons.
6. Adapter le lanceur aux listes de mods par suite, en tenant compte du travail #900. Conserver les suites existantes sans qualité ; ajouter les configurations qualité et Space Age nécessaires sans installer ou mettre à jour silencieusement le jeu.

Les vérifications de règles déterministes doivent utiliser l’API et des assertions exactes ou des tolérances adaptées. Si des essais aléatoires sont nécessaires, définir avant exécution le nombre de fabrications et les intervalles d’acceptation ; une poignée de sorties ne constitue pas une validation de probabilités faibles.

**Sortie attendue :** corpus reproductible, protocole d’oracle et règles confirmées pour les recettes réelles. Les comportements des recettes synthétiques sont explicitement classés comme confirmés ou restant à vérifier. Aucun déploiement dans une sauvegarde de partie principale.

### B — Étendre l’identité des flux et la persistance

**Fichiers centraux :** `modfiles/backend/calculation/structures.lua`, `backend/data/{FactoryItem,SimpleItem,Recipe,Fuel,DistrictItem,DistrictItemSet,Floor}.lua`, sérialisation, validation et migrations associées.

1. Ajouter `quality_proto` aux modèles qui représentent des objets solides ; laisser fluides et pseudo-flux sans qualité.
2. Ajouter la qualité configurée à `Recipe`, indépendamment de `Machine.quality_proto`. Respecter `can_set_quality` ; prévoir son changement après création de ligne.
3. Étendre `pack_item`/`unpack_item` ; tester l’aller-retour et l’absence de collision. Utiliser ces mêmes clés pour les districts, priorités, détection des doublons et configurations de solveurs.
4. Pour la première livraison, conserver les objets libres gaussiens des plans ordinaires et vérifier leur non-régression. Leur adaptation par qualité est différée au lot I ; l’approche de `matrix_simple_free_items` y sera adaptée à `Floor` et au moteur gaussien actuels, sans reprendre ses anciens fichiers et numéros de migrations en bloc.
5. Mettre à jour `pack`, `unpack`, `validate`, duplication et presse-papier. Une même usine peut demander du fer normal et du fer rare sans collision.
6. Prévoir la migration des objets vivants et des exports anciens. Recalculer les résultats dérivés, reconstruire les maps et effacer les bases de solveur devenues incompatibles.
7. Réserver une version de développement cohérente et un marqueur de schéma qualité pour les échanges si nécessaire. Ne pas copier la migration expérimentale `2.1.99`, ni réutiliser le numéro d’une migration amont déjà existante.

**Sortie attendue :** anciens plans interprétés comme normal, nouveaux plans multiqualités Simplex stables à la sauvegarde/relecture et à l’export/import. Les résultats sans effet qualité restent identiques aux références ; les configurations gaussiennes ordinaires sont préservées.

**Risque particulier :** un export de la variante vers la 2.1.18 officielle pourrait perdre les champs de qualité qu’elle ignore. Définir une identification du format et avertir de cette incompatibilité ; ne pas promettre de compatibilité descendante complète avec un mod qui ne possède pas la fonctionnalité.

### C — Construire les coefficients de production et de consommation

**Fichiers centraux :** `backend/handlers/{generator,generator_util}.lua`, `backend/data/Recipe.lua`, `backend/calculation/{solver,solver_util,structures}.lua`.

1. Conserver `can_set_quality`, les règles de produits et les indices/provenances nécessaires aux appels natifs. Ne pas fusionner trop tôt des produits de même nom mais de règles différentes.
2. Construire les qualités d’ingrédients à partir de la recette configurée. Les fluides gardent leur température et leur quantité existantes.
3. Calculer les sorties par qualité selon les règles validées au jalon A. L’effet reçu est l’effet final de ligne, après limites et conversion de précision ; pas une somme indépendante des modules.
4. Respecter les produits non affectés, bornes, décalages, qualité maximale accessible, chaines non vanilla et effets négatifs autorisés.
5. Préférer `LuaRecipePrototype.get_product_amount(index, productivity)` pour les recettes réelles, conformément au chemin 2.1 de `sw-rates`. Préserver pour les recettes synthétiques la distinction entre quantité moyenne et quantité affectée par la productivité. Vérifier explicitement la combinaison des deux effets ; ne pas partir de la quantité nette déjà amputée de catalyseurs.
6. Réduire les entrées/sorties uniquement après résolution complète vers les mêmes flux. Reconstituer les catalyseurs visibles avec les mêmes identités.
7. Produire des maps communes par machine et par seconde, d’abord utilisées pour la qualité par Simplex. Les autres moteurs ne doivent pas recevoir un plan qualité sans diagnostic tant que leur support n’est pas validé. Reconstruire les `SimpleItem` qualifiés dans les résultats, y compris pour les lignes à débit nul.
8. Pour le choix de recettes, conserver la carte de candidats par objet de base, puis vérifier leur compatibilité avec le flux qualifié. Une recette qui améliore l’objet vers lui-même ne doit pas être éliminée parce que ses noms d’entrée et de sortie sont égaux.

**Sortie attendue :** débit total conservé lors de sa répartition, probabilités positives de somme 1, aucune substitution entre qualités, aucun faux flux de qualité pour les fluides ou l’énergie. Cas de produit fixe, doublons et catalyseurs validés contre l’oracle.

### D — Intégrer et vérifier Simplex ; délimiter les autres moteurs

**Fichiers centraux :** `simplex_engine.lua`, `SimplexTableau.lua`, `Floor`, `solver.lua` et la barre du solveur. Les deux autres moteurs sont concernés ici par la non-régression et le diagnostic de capacité ; leur adaptation qualité appartient au lot I.

1. Ajouter un contrôle central du moteur pour les plans utilisant des flux de qualité : expliquer qu’ils nécessitent Simplex, proposer la conversion explicite de l’usine et bloquer les calculs incompatibles. Une machine ou un module de qualité supérieure, déjà pris en charge pour ses caractéristiques, ne doit pas être confondu avec un plan exploitant des flux qualifiés. Ne pas convertir silencieusement un plan ni conserver de résultats anciens comme s’ils étaient actuels.
2. Pour réduire le périmètre initial, demander Simplex sur tous les étages d’une usine qui exploite les flux de qualité. Les autres usines peuvent continuer à utiliser les moteurs et mélanges de moteurs existants. Le support de la qualité dans les étages mixtes sera réexaminé avec le lot I.
3. **Simplex :** vérifier les contraintes de non-négativité, demandes et flux d’intermédiaires. Examiner les importations de boucle actuellement autorisées et l’influence de l’ordre des lignes sur leur détection.
4. Introduire ou adapter les contraintes explicites nécessaires lorsqu’un intermédiaire doit être produit exclusivement sur place. Distinguer besoin externe autorisé, déficit et cible impossible ; ne pas traiter les poids comme une interdiction d’importation.
5. Rendre visibles les importations et exportations par qualité. Une cible insatisfaite ou un objectif impossible ne doit pas être annoncé comme réalisé parce que d’autres qualités du même objet sont produites.
6. Relier les exigences définies par nombre de machines à la bonne ligne et au flux qualifié. Une machine peut produire plusieurs qualités : plusieurs objectifs ne doivent pas créer des contraintes contradictoires ou écraser une exigence existante sans diagnostic.
7. Vider et reconstruire les bases en cache lorsque changent recette, qualité, modules, recherches, contraintes ou prototypes. Un même ensemble de clés avec des coefficients différents peut aussi invalider une solution.
8. Vérifier Simplex contre des solutions calculées à la main et l’oracle de coefficients. La comparaison qualité avec Gaussien est différée au lot I. Les trois moteurs gardent des tests de non-régression sur les plans ordinaires.

Pour les bilans fermés, vérifier qu’aucune variable d’apport externe ne peut satisfaire l’intermédiaire concerné, ou que sa borne impose zéro. L’autorisation d’exporter un surplus se règle séparément. Les liens de YAFC et les entrées explicites d’Upcycle fournissent deux références de cette distinction. Si une variable de déficit sert au diagnostic, son résultat doit rester un objectif insatisfait, même lorsque le solveur trouve une solution numérique optimale.

**Sortie attendue :** production normale et rare simultanée, réemploi de coproduits dans une autre ligne, boucle de recyclage dissipative sur un étage, besoin externe visible et interdiction d’importation réellement respectée. Aucun nombre négatif de machines ni flux non fini accepté silencieusement.

### E — Étages et étapes particulières

1. Transporter chaque flux qualifié aux limites des sous-étages et appliquer correctement le facteur de mise à l’échelle du parent. Comparer à des références aplaties sur des problèmes dont la solution est unique.
2. Vérifier les étages Simplex repliés/dépliés, lignes désactivées et changements de recette principale. La qualité de cette recette ne doit pas être perdue à la frontière. Vérifier aussi le diagnostic empêchant une usine qualité d’utiliser un étage d’un autre moteur pendant cette première livraison.
3. Adapter les bilans de district pour que les déficits/surplus des qualités ne se compensent jamais entre eux.
4. Traiter l’extraction, les carburants/résidus, cultures, décomposition, recherche et lancements selon leurs règles propres. Les méthodes des vrais prototypes d’objets restent préférables aux multiplicateurs supposés.
5. Préserver énergie, chaleur, émissions, contraintes de lieux et températures.
6. Diagnostiquer les cycles qui traversent des sous-étages et demandent une adaptation simultanée de leurs solutions internes. Pour la première livraison, placer ces boucles sur un même étage matriciel si le contrat actuel ne peut les résoudre ; expliquer la limite dans l’interface et la documentation.

**Sortie attendue :** les scénarios usuels de chaine et de recyclage fonctionnent dans le cadre validé ; chaque étape synthétique existante possède des tests ou une limite précise. Si une catégorie demeure non prise en charge, le résultat global n’est pas présenté comme un support complet sans réserve.

Une résolution globale de toutes les lignes à travers la hiérarchie est une option distincte si les cycles répartis deviennent indispensables. Elle change le contrat d’étage et les choix de solveurs ; elle ne doit pas être introduite comme abstraction générale avant d’avoir un cas utilisateur qui la nécessite.

### F — Valider la maquette puis intégrer l’interface

**Prérequis :** scénario calculé du jalon C ; modèles stables du jalon B. La maquette peut précéder la fin des solveurs, mais doit montrer des données fiables.

| Proposition | Description | Usage recommandé |
| --- | --- | --- |
| A — Cellules distinctes | Même mise en page, un badge par qualité et les actions existantes sur chaque cellule. | **Première proposition recommandée** : sémantique claire, faible changement de comportement. |
| B — Cellules groupées | Une cellule par objet avec détail déroulant des qualités ; les actions choisissent une qualité exacte. | Alternative compacte à comparer en maquette ; reprendre l’idée de #576 sans masquer les déficits. |
| C — Sous-lignes | Une sous-ligne par qualité produite. | À comparer uniquement si les deux premières deviennent illisibles ; risque de hauteur excessive. |

La maquette doit présenter une ligne avec plusieurs qualités, leur consommation dans d’autres lignes, un excédent, un besoin externe et un objectif insatisfait. Valider visuellement la densité, les infobulles, les actions et la différence entre qualité de recette et qualité de machine avant le code UI important.

Puis :

1. Sélection de qualité dans les objectifs et les recettes ; possibilité de modifier une ligne existante et de recalculer.
2. Clic sur un coproduit rare → recettes compatibles pour le consommer ; clic sur un ingrédient rare → choix pour le produire. Héritage explicite de la qualité concernée.
3. Badge et nom de qualité dans produits, ingrédients, priorités, diagnostics, objets libres et districts. Tri déterministe qui ne dépend pas d’un niveau vanilla supposé.
4. Cohérence des vues principale, compacte, étages dépliés et archivage.
5. Affichage clair du mode qualités débloquées / hypothèse future et de son effet sur les probabilités.
6. Réutilisation des styles et couleurs du projet, textes anglais dans la locale du code, traductions nouvelles séparées dans le sous-module approprié. Ne pas modifier les anciennes traductions sans nécessité.

Le ticket YAFC #472 précise un cas à montrer dans la maquette : demander une sortie légendaire ne signifie pas choisir une recette légendaire ni remplir automatiquement tous les emplacements de modules qualité. L’action doit préserver l’objectif et présenter la qualité d’entrée/configuration proposée avec les sorties calculées ; l’optimisation automatique des modules demeure hors périmètre.

**Sortie attendue :** captures de Factorio vérifiées sur les cas calculés, actions sur les bonnes qualités et aucun regroupement qui fait croire qu’un flux normal satisfait un besoin rare. Un contrôle de syntaxe ne remplace pas cette vérification du rendu.

### G — Relier les échanges et les actions dans le jeu

1. Copie/collage d’objectifs, résultats, carburants, lignes et étages avec qualité conservée ; refus des doublons seulement à identité complète égale.
2. Export/import et API distante : documenter les nouveaux champs et les marqueurs de compatibilité. Tester les anciens exports et une qualité de mod retirée.
3. Plans de machines : qualité de machine et qualité de recette correctement distinctes. Vérifier le champ de qualité de recette dans l’API de plan en vigueur avant de l’écrire.
4. Filtres d’inserteurs, répartiteurs et signaux de combinateurs : qualité exacte, noms Factorio réels ; maintenir le traitement spécifique des fluides.
5. Pipette, infobulles et autres actions : ne pas perdre la qualité au passage entre modèle et API.
6. Invalidation et recalcul après changement de recherche, de force, de configuration de mods ou d’intégration scriptée. Aucun cache global de probabilités sans clé de contexte et politique d’invalidation vérifiée.

**Sortie attendue :** les valeurs affichées et les objets transmis au jeu désignent les mêmes qualités ; aucune régression sur les échanges normaux.

### H — Valider, documenter et préparer la contribution

1. Exécuter les suites existantes et les nouvelles suites dans les environnements choisis ; les résultats sont consignés avec versions, mods et configurations.
2. Réaliser les scénarios utilisateurs et comparer sorties du moteur, bilans du plan et diagnostics.
3. Vérifier les sauvegardes anciennes et nouvelles, fermetures/réouvertures, migrations et changements de prototypes.
4. Mesurer génération, résolution et rendu dans Factorio sur plusieurs tailles de plans, sans attribuer au jeu la durée d’un appel d’automatisation. Comparer la 2.1.18 de référence et la branche qualité sur les mêmes entrées ; documenter répétitions et médianes avant toute conclusion.
5. Protéger les faibles probabilités : ne pas supprimer un flux du modèle parce que son affichage arrondit à zéro. Ajuster localement les seuils seulement lorsqu’un cas reproductible le justifie.
6. Documenter le calcul moyen, les frontières de sous-étages, les importations, le mode futur et les catégories non encore validées.
7. Préparer une contribution coordonnée avec le mainteneur et `vapopescu`, en citant le travail réutilisé. Le README officiel demande une discussion préalable ; préparer le contenu sans envoyer de message tant que l’utilisateur ne l’a pas demandé.

**Sortie attendue :** critères fonctionnels satisfaits, limites vérifiées et compte rendu des essais. L’acceptation amont et la publication du mod restent des étapes séparées ; elles ne sont pas présumées par ce plan.

### I — Étendre aux autres solveurs après la première livraison

1. **Gaussien en deuxième :** convertir objets libres, diagnostics et priorités en références qualifiées ; traiter dépendances et solutions négatives, puis comparer à Simplex sur des problèmes à solution unique. Réutiliser les contrats de modèles et coefficients existants.
2. Autoriser les étages mixtes uniquement après validation de leurs transferts qualifiés et erreurs ; lever alors les restrictions initiales correspondantes.
3. **Séquentiel en dernier :** adapter les demandes, priorités, satisfaction et consommation des sous-produits. Vérifier l’influence de l’ordre et afficher les limites des boucles ; ne pas remplacer un équilibrage simultané par une succession d’approximations cachées.
4. Maintenir les mêmes formats de données ; chaque moteur exprime ses capacités sans dupliquer les modèles d’objets ni les probabilités.

**Sortie attendue :** élargissement vérifié du support, sans reprendre toute l’implémentation des flux ni retarder la livraison Simplex déjà utile.

## 3. Matrice minimale d’acceptation

Ces scénarios définissent une couverture fonctionnelle à construire, pas une liste de tests déjà réussis. Les cas sont répartis entre tests déterministes, comparaisons au moteur et vérification visuelle.

| Famille | Scénario | Invariant / résultat attendu |
| --- | --- | --- |
| Référence | quality absent ou effet nul, anciens plans normaux | Même bilan que la base officielle ; aucun faux objet de qualité. |
| Répartition | Une ligne normale avec modules qualité | Somme des débits par qualité égale au débit total attendu ; rendement normal réduit à sa juste fraction. |
| Chaine | Coproduits peu communs consommés par une autre recette | Qualité exacte conservée, surplus résiduel correct, besoins externes visibles. |
| Objectifs | Même objet demandé en normal et rare | Deux objectifs distincts, calcul et satisfaction séparés. |
| Productivité | Portion productive et portion exclue, avec qualité | Quantités et qualités conformes au moteur ; catalyseurs non perdus. |
| Contraintes de produit | Qualité fixe, bornes, décalage, produit non affecté | Aucun tirage appliqué contre la règle du produit ; regroupement après résolution. |
| Recette vers elle-même | Entrée et sortie de même objet, avec transformation de qualité | Le changement de qualité survit à la réduction du bilan. |
| Fluide | Recette mixte, plusieurs températures | Fluide unique par température, sans qualité ; besoins solides qualifiés. |
| Déblocages | Rare seul accessible, puis épique/légendaire | Distribution correspondant au contexte explicite ; recalcul après recherche. |
| Mods de qualité | Chaines disjointes, qualités cachées, effet négatif ou élevé | Valeurs positives, somme 1 et identité correcte ; aucune addition arbitraire d’IDs. |
| Recyclage | Boucle dissipative, matières perdues et qualités réemployées | Bilan matriciel fini, pertes respectées, pas de matière créée ni d’importation cachée. |
| Intermédiaire fermé | Interdiction d’importer le produit rare réutilisé | Résolution interne ou diagnostic d’impossibilité ; une pénalité seule ne suffit pas. |
| Premier moteur | Plan de qualité Simplex, puis tentative de passage vers un autre moteur | Résultats exacts dans le périmètre Simplex ; restriction explicite et aucun résultat trompeur avec un moteur non pris en charge. |
| Extension I | Problème à solution unique avec Gaussien et Simplex | Comparaison qualité différée à l’extension ; coefficients partagés et résultats cohérents. |
| Ordre | Lignes réordonnées dans un plan cyclique | Ne pas confondre dépendance du séquentiel et stabilité mathématique d’une configuration matricielle. Vérifier la politique d’importations du Simplex. |
| Étages | Transfert de qualité entre sous-étage Simplex et parent Simplex | Bilan cohérent après mise à l’échelle ; diagnostics par qualité. Étages mixtes qualité différés au lot I. |
| Machines | Objectif défini par nombre de machines avec plusieurs sorties qualifiées | Bonne ligne associée ; exigences multiples traitées ou refusées explicitement. |
| Étapes synthétiques | Extraction, cultures, décomposition, recherche, carburants, lancement | Règles vérifiées séparément, qualité absente sur les pseudo-flux abstraits. |
| Persistance | Sauvegarde, duplication, export/import et disparition d’une qualité | Aucun déclassement silencieux ; anciens plans migrés et configs invalides identifiées. |
| UI et actions | Vue compacte, district, copie, filtres et plans | Même identité partout ; badges et commandes cohérents. |
| Numérique | Débit de très faible probabilité, grandes demandes, boucle presque sans pertes | Bilan conservé et diagnostics corrects ; absence de valeur non finie acceptée. |

## 4. Coordination avec les changements amont

La branche part du tag demandé. Ne pas ajouter spontanément les neuf commits suivants de `upstream/master`, ni fusionner les PR en cours. Réexaminer les différences au début des lots D et F : #919 touche les solveurs et les structures, #916/#917 les configurations Simplex et l’interface, #897 le générateur et les lieux, #900 les recettes agricoles et les essais, #822 le tri des lignes.

Si un changement devient nécessaire pour éviter un défaut de la base ou une double implémentation, l’intégrer de manière ciblée avec une comparaison et une justification. Le plan de reprise de `implement_quality` consiste à adapter les champs, références et interactions utiles, en laissant les anciens moteurs, calculs manuels et migrations expérimentales hors de la branche.

Les commits de reprise doivent préserver l’attribution des auteurs concernés et décrire clairement l’adaptation effectuée. Avant une proposition externe, fixer le périmètre avec le mainteneur pour éviter de développer une UI en contradiction avec #843 ou une configuration qui duplique #917.

## 5. Discord : complément possible ultérieurement

La consultation est différée à la demande de l’utilisateur. Deux modes restent envisageables : une session Discord ouverte dans un navigateur accessible, avec autorisation de lecture d’un salon identifié ; ou un export limité des discussions pertinentes. Les recherches porteraient sur quality, les travaux de `vapopescu`, les règles natives et les décisions de structure/UI.

Une session navigateur permet une discipline de lecture, mais ne constitue pas à elle seule une restriction technique des droits du compte. Pour une lecture techniquement restreinte via un bot, il faut que les responsables du serveur autorisent son installation et lui donnent les droits de voir le salon et lire l’historique, avec l’accès au contenu des messages nécessaire. Cela ne dépend pas seulement du consentement d’un membre. Sources : [permissions Discord](https://docs.discord.com/developers/topics/permissions), [lecture des messages](https://docs.discord.com/developers/resources/message).

Aucun bot, connexion ou collecte Discord n’a été configuré. Les futures idées collectées devront être attribuées et confrontées au code/API ; elles ne remplaceront pas la validation du moteur.
