# Factory Planner : UX, solveurs et limites de modélisation

État vérifié le **16 octobre 2026**. Périmètre : Factorio et ses extensions officielles, notamment Space Age et Quality ; les compatibilités avec les mods tiers sont exclues des recommandations.

**Méthode et corpus :** recensement exhaustif par l’API publique de `ClaudeMetz/FactoryPlanner`, avec `state=open`, `per_page=100`. La réponse contient 66 identifiants distincts : **61 issues et 5 PR**, séparés grâce au champ `pull_request`. Ce sont des effectifs d’inventaire, pas des mesures de couverture. Lecture des descriptions de cet ensemble, des discussions pertinentes, des différences des PR #919 et #921 et de l’arbre final de #921. Comparaison avec le code local au commit `c7eed238`, sans modification du programme. Les API officielles JSON consultées annoncent **Factorio 2.1.22, API 6**. Les règles sont complétées par le wiki officiel et les prototypes de l’installation locale 2.1.

Les discussions ont d’abord été lues par API ; après la limite des lectures anonymes, les pages GitHub ont complété les accès manquants. Les doublons entre corps, commentaires et références croisées ne sont pas comptés comme de nouvelles issues. Les anciens résultats des moteurs de recherche ne servent pas à décider si un ticket est encore ouvert. Aucun essai en jeu, aucune mesure de performance et aucune vérification des statuts CI des PR ne sont revendiqués dans cette étude.

## 1. Les conclusions qui changent les priorités

1. **Le calcul à partir des entrées avance réellement, mais la PR ouverte n’est pas une fonctionnalité utilisable complète.** #919 modifie les trois moteurs ; son raccordement aux données renvoie encore une liste vide pour les ingrédients imposés.
2. **Le besoin de bruler un sous-produit possède déjà un ticket précis : #806.** Le bilan carburant existe déjà ; le sélecteur des consommateurs, le choix de la machine et la fixation du carburant restent les principaux obstacles d’accès. L’équilibrage entre sous-étages constitue une limite supplémentaire.
3. **La chaleur est partiellement représentée.** Les besoins des échangeurs et le chauffage d’Aquilo existent comme deux flux distincts. Les réacteurs et tours chauffantes ne sont pas encore générés comme producteurs : on ne peut donc pas fermer correctement toute leur chaine énergétique.
4. **La PR qualité récente est bien le travail de `vapopescu` déjà étudié, devenu PR #921.** Elle couvre davantage de moteurs que notre livraison Simplex. Notre code va plus loin sur le recours aux API natives, les déblocages et les contraintes explicites de flux. Une fusion globale serait une mauvaise unité de travail.
5. **Le jeu officiel comporte d’autres limites importantes au-delà de l’énergie :** fraicheur de la science agricole, pertes par péremption pendant le transport, approvisionnement des plateformes en astéroïdes, trajets et transferts entre planètes, stockage énergétique et contraintes de disposition.

## 2. « Input-based solving » et feuille de route

### Ce que dit réellement #87

Le [texte initial de #87](https://github.com/ClaudeMetz/FactoryPlanner/issues/87) envisage une usine orientée exclusivement entrées ou sorties. **Les derniers échanges corrigent cette restriction** : `vapopescu` explique que les moteurs matriciels manipulent des contraintes, et le mainteneur accepte que cette limitation concerne seulement le séquentiel.

Il faut donc distinguer les demandes suivantes :

| Demande | Sens du modèle |
| --- | --- |
| « Je dispose de 100 minerais/s » | Quantité imposée ou plafond disponible : ces deux sens doivent être distingués. |
| « Consommer tous les déchets produits » | Obligation de consommation, différente d’un simple plafond. |
| « Avec au plus 100 minerais/s, produire le plus de circuits » | Contrainte d’entrée et objectif à maximiser. |
| « Produire 10 circuits/s avec au plus 100 minerais/s » | Sortie demandée et entrée plafonnée ; signaler si le problème est impossible. |
| « Produire plusieurs objets » | Définir leurs priorités ou leur proportion ; une entrée seule ne choisit pas les sorties désirables. |

Une remise à l’échelle proportionnelle d’un plan existant peut aider pour une seule entrée, mais ne remplace pas ces contraintes lorsque plusieurs ressources, recettes alternatives ou boucles interviennent. Le contournement par les barils et la consommation de sous-produits que tu avais décrit figure déjà dans [#843](https://github.com/ClaudeMetz/FactoryPlanner/issues/843).

### État de la PR #919

[PR #919](https://github.com/ClaudeMetz/FactoryPlanner/pull/919), ouverte le **9 octobre**, non brouillon, tête relevée `bd49bad55bced269b9c5039269d7b9efd623e1a7`.

La différence examinée :

- place les objectifs et les entrées imposées dans `FactoryData` ;
- branche `factory_data.ingredients` sur Simplex ;
- ajoute les ingrédients imposés au second membre du Gaussien, avec le signe opposé aux produits ;
- fournit l’approvisionnement initial au séquentiel et ajuste son agrégation ;
- simplifie la détection des sous-produits disponibles pour le séquentiel.

**La limite est explicite dans `get_factory_items` :** le code contient un `TODO` pour récupérer les ingrédients depuis les données, puis `return products, {}`. La description de PR confirme que l’interface et leur raccordement restent à faire. Le commentaire du mainteneur est favorable, sans annoncer de livraison.

Pour notre branche, il faudra aussi conserver l’identité qualifiée de chaque entrée, les contraintes de sens du flux, les poids, les objectifs par machines et la persistance. Nos réglages « import autorisé/interdit » ne donnent pas encore une quantité maximale disponible : le code local de Simplex laisse toujours la boucle des ingrédients limités vide.

**Point de conception à résoudre avant intégration :** l’entrée imposée doit borner l’import total correspondant. Elle ne doit pas coexister avec une autre variable d’import sans limite qui contournerait ce plafond. Il faut également distinguer maximisation réelle, cible souhaitée et satisfaction partielle. Ces propriétés ne sont pas démontrées par le simple branchement de la liste dans le tableau.

### Comment relire #840 aujourd’hui

La [feuille de route #840](https://github.com/ClaudeMetz/FactoryPlanner/issues/840) donne les dépendances et l’intention du mainteneur ; elle n’est pas une liste intégralement encore à réaliser.

| Élément de la feuille de route | État utile pour nous |
| --- | --- |
| Solveur par étage #768 | Fermé, annoncé réalisé par #895 ; présent dans la base locale. |
| Configuration des poids Simplex #866 | Fermé, annoncé réalisé par #917 ; repris dans notre intégration de la 2.1.19. |
| Réorganisation des actions et structures communes | Travaux préparatoires déjà repris dans la base ; ne pas les reproposer comme une nouvelle réécriture. |
| Calcul par entrées #87 | Toujours ouvert, PR #919 partielle. |
| Catégorie « sous-produits » #843 | Toujours ouverte ; vise à mieux représenter produits, ingrédients et leurs fractions utilisées ou excédentaires. |
| Qualité #576 / #577 | Toujours ouverts, PR #921 en brouillon ; notre branche possède son propre support Simplex. |
| Tri topologique #338 / PR #822 | PR en brouillon, volontairement différée ; ne constitue pas un prérequis au calcul par entrées. |
| Solveur séquentiel par graphe #844 | Idée exploratoire, pas une condition nécessaire à #919. |
| Modification directe d’une quantité #418 | À reconsidérer avec les objectifs et entrées imposées ; le retour aux pourcentages de ligne n’est pas la solution prévue. |

La [discussion de #822](https://github.com/ClaudeMetz/FactoryPlanner/pull/822) explique qu’un ordre peut modifier les importations proposées et les coupures de cycles. Son algorithme choisit des arcs à retirer selon une heuristique : **trier ne résout pas une boucle de recyclage** et ne remplace pas une politique explicite sur les flux externes.

## 3. Consommer un sous-produit comme carburant

### Ce qui existe et ce qui manque

[#806](https://github.com/ClaudeMetz/FactoryPlanner/issues/806) donne exactement l’exemple du combustible solide issu du recyclage des déchets : cliquer sur ce sous-produit en mode consommation devrait proposer une chaudière, puis lui attribuer ce combustible en ignorant le choix par défaut. Le mainteneur relie ce problème à [#689](https://github.com/ClaudeMetz/FactoryPlanner/issues/689), pour les produits issus de la combustion, par exemple les cellules d’uranium usées.

Dans le code local, `solver.lua` ajoute déjà le carburant aux ingrédients et son éventuel résidu aux produits. Le carburant solide conserve sa qualité. En revanche, `recipe_dialog.lua` cherche les consommateurs dans les cartes de recettes ; `recipe_nets_item` examine les ingrédients de recette, ce qui n’inclut pas le carburant de la machine. Le lien manque donc entre **recette + machine compatible + carburant choisi**.

« Une recette quelconque » signifie ici toute recette dont **au moins une machine compatible** accepte ce carburant. On ne peut pas alimenter un assembleur électrique en charbon ; les nutriments des biochambres appartiennent également à un usage spécifique. Le choix de recette seul ne suffit pas à définir cette compatibilité.

| Besoin concret | État / condition |
| --- | --- |
| Réutiliser un combustible dans une chaudière ou un four déjà configuré | Bilan matière présent ; configuration manuelle possible. |
| Trouver ce consommateur depuis le sous-produit | Manque identifié par #806. |
| Dimensionner la ligne pour absorber le combustible | Contraintes de débit et priorité explicite nécessaires ; le séquentiel exclut le carburant du calcul de consommation ordinaire sauf s’il est prioritaire. |
| Répartir un surplus entre plusieurs consommateurs | Résolution simultanée, avec import autorisé ou interdit clairement défini. |
| Bruler le surplus sans besoin de vapeur ou d’électricité | Demande un débouché autorisé ou une fonction de destruction ; une chaudière réelle s’arrête si sa vapeur ne peut plus sortir. |
| Bruler des produits biologiques en tour chauffante | Producteur de chaleur manquant, à traiter avec #798. |
| Fermer une boucle de carburant entre plusieurs sous-étages | Limité par leur résolution indépendante et leurs proportions internes figées. |

Le [diagnostic local des carburants qualifiés](29-fours-et-carburants-qualifies.md) documente déjà cette dernière limite : un sous-étage choisit son mélange de combustibles avant de connaitre les disponibilités du parent. **Changer de moteur dans ce sous-étage ne le transforme pas en optimisation globale.** Réunir les consommateurs qui se partagent le surplus dans le même étage est le contournement actuel documenté. Ces anciens essais n’ont pas été rejoués dans la présente étude.

### Approches possibles

| Proposition | Avantage | Limite |
| --- | --- | --- |
| **Action « Utiliser comme carburant » sur le surplus** | Périmètre ciblé ; demande ensuite la machine et sa recette si nécessaire. | Doit rendre visible le sort des sorties produites et des combustibles manquants. |
| Ajouter tous les consommateurs de carburant au sélecteur de recettes | Parcours proche de #806. | Liste très large ; une même recette peut nécessiter une machine précise pour être pertinente. |
| Optimiser automatiquement l’affectation de tous les carburants | Répond au problème général de répartition. | Beaucoup plus large : choix de machines, objectifs concurrents, disponibilités et politiques de surplus. |

**Premier choix recommandé : l’action dédiée**, éventuellement accompagnée d’un filtre « inclure les usages comme carburant » dans le sélecteur. Elle doit préserver la qualité et configurer explicitement le combustible. Le dimensionnement à partir du surplus se raccorde ensuite aux contraintes par entrées. Il n’est pas nécessaire de commencer par un optimiseur automatique de toutes les machines.

## 4. Électricité, chaleur et réacteurs

### État vérifié dans le code

[#81](https://github.com/ClaudeMetz/FactoryPlanner/issues/81) est fermé : le mainteneur y annonce l’électricité puis répartit les autres sources entre #798, #799 et #800. Le générateur local crée la pseudo-recette `impostor-electricity` pour les types `generator` et `burner-generator`. La consommation électrique des machines et des diffuseurs participe au bilan.

Pour la chaleur, `solver.lua` ajoute séparément `custom-heat-power` et `custom-heating-power`. Le générateur les déclare comme ingrédients seuls. **Ce sont des demandes calculées, sans chaine complète de production de chaleur.**

| Source ou usage officiel | Limite principale |
| --- | --- |
| Chaudière → vapeur → machine à vapeur / turbine | Chaine déjà représentable ; respecter températures, plafonds et consommation réelle de fluide. |
| Réacteur nucléaire → chaleur → échangeur → turbine | Réacteur absent comme producteur ; #798. |
| Tour chauffante → chaleur → chauffage / électricité | Même famille `reactor`, donc même manque de génération ; #798 doit aussi couvrir ce cas Space Age. |
| Fusion → plasma → générateur → refroidissement | Types spécifiques non couverts ; #800. |
| Solaire et accumulateurs | Source solaire manquante ; #799. Un débit moyen n’est pas un dimensionnement du stockage. |
| Foudre de Fulgora | #799 ; moyenne dépendante de la surface couverte et du rendement net, avec stockage. |
| Chauffage d’Aquilo | Demandes des machines présentes ; infrastructure et disposition réelle non décrites intégralement par les lignes de production. |

### Réacteurs : les paramètres qui comptent

Le [wiki du réacteur nucléaire](https://wiki.factorio.com/Nuclear_reactor) décrit une combustion continue, y compris si la chaleur n’est plus utilisée, et un bonus thermique par voisin actif. À qualité normale, une cellule dure 200 secondes. Le [prototype officiel](https://lua-api.factorio.com/latest/prototypes/ReactorPrototype.html) fournit notamment `consumption`, `neighbour_bonus`, `energy_source` et `scale_energy_usage`. Le choix du combustible et la disposition ne peuvent pas être déduits d’une recette de fabrication du bâtiment.

La [note jointe à #798](https://github.com/user-attachments/files/32131018/reactor-neighbour-bonus.md), lue intégralement, propose une largeur de bloc et une conversion en machines « effectives ». Elle affirme que le bonus augmente aussi la consommation de combustible. **Cette affirmation est en contradiction avec le modèle décrit par le wiki officiel ; elle doit être vérifiée dans le moteur 2.1 avant de reprendre sa formule.** Les prototypes Lua seuls ne prouvent pas comment le moteur applique ce bonus. Il ne faut donc pas utiliser cette pièce jointe comme un oracle de calcul.

Pour un premier support, proposer des réacteurs isolés, ou un groupe dont le nombre de réacteurs et de voisinages actifs est explicitement choisi. Éviter d’inférer un bloc rectangulaire à partir d’un nombre fractionnaire de machines. La mise à l’échelle d’un groupe doit conserver ses rapports combustible/chaleur/résidus, sans inventer de voisins.

La [tour chauffante](https://wiki.factorio.com/Heating_tower) est particulièrement pertinente pour ton besoin : elle brule les produits biologiques et produit de la chaleur avec un rendement de 250 %. Elle continue à consommer à température maximale. Elle peut donc servir à éliminer un surplus, avec une chaleur récupérée ou dissipée selon le scénario choisi.

**Un seul flux thermique pour le calcul** est la proposition la plus petite : il alimente aussi bien les échangeurs que le chauffage d’Aquilo. On peut conserver deux lignes de présentation pour expliquer les usages. Deux ressources indépendantes feraient croire que la même chaleur ne peut pas servir aux deux demandes.

Les [conduites de chaleur](https://wiki.factorio.com/Heat_pipe) imposent des contraintes de température et de transport liées à leur disposition. Un bilan total positif en MW ne garantit pas que le bout d’une conduite soit assez chaud. Le wiki précise également qu’elles ne perdent pas spontanément leur chaleur dans l’environnement : ne pas inventer une perte proportionnelle à leur longueur ; distinguer gradient de température et chaleur effectivement consommée.

### Fusion : une chaine distincte

Le [réacteur à fusion](https://wiki.factorio.com/Fusion_reactor) utilise combustible, électricité et fluorocétone froide ; le bonus de voisinage modifie la température du plasma. Le [générateur](https://wiki.factorio.com/Fusion_generator) produit de l’électricité et rend du fluide chaud à refroidir. Il faut donc représenter la boucle et les auxiliaires, afficher une puissance nette et traiter le stock initial de fluide séparément de son débit d’appoint.

La [définition officielle de `FusionGeneratorPrototype`](https://lua-api.factorio.com/latest/prototypes/FusionGeneratorPrototype.html) utilise une formule thermique différente de `GeneratorPrototype` : elle ne soustrait pas la température par défaut dans la formule publiée. Réutiliser aveuglément le calcul d’une turbine ordinaire serait incorrect. Température, plafond de puissance et débit de fluide doivent rester des coefficients distincts.

### Solaire et foudre

Le [solaire](https://wiki.factorio.com/Solar_panel) impose de séparer production maximale, moyenne et réserve nocturne. Sur une plateforme stationnaire, il n’y a pas de cycle jour/nuit ; pendant un trajet, le coefficient solaire varie. Les 42 kW moyens d’un panneau normal sur Nauvis ne sont donc pas une constante universelle.

Pour la [foudre](https://wiki.factorio.com/Lightning_rod) et les [collecteurs](https://wiki.factorio.com/Lightning_collector), surface couverte, chevauchements, qualité, pertes et stockage influencent le résultat. Multiplier une production moyenne par le nombre de collecteurs sans tenir compte du chevauchement pourrait compter plusieurs fois la même ressource. #536, le rattachement à une surface réelle, aidera à obtenir les bons paramètres ; un mode hypothétique explicite doit rester possible pour préparer une planète non visitée.

## 5. PR qualité #921 : comparaison avec notre implémentation

[PR #921](https://github.com/ClaudeMetz/FactoryPlanner/pull/921), créée le **13 octobre**, mise à jour le **15 octobre**, toujours **en brouillon**. Tête relevée : `5695210cb3f647553e857a49053675888c2b5a8a`. Comparaison de l’arbre à ce commit, et non addition des changements intermédiaires de son historique.

| Sujet | PR #921 | Notre code à `c7eed238` |
| --- | --- | --- |
| Identité des objets | Nom, type et qualité dans les clés ; objectifs et carburants qualifiés. | Même principe ; formats de clés et migrations propres au fork. |
| Calcul des probabilités | Fonction manuelle `determine_quality_ditribuiton` dans `solver_util.lua`. | `LuaQualityPrototype.get_roll_chances`, avec contexte des recherches ou mode futur explicite. |
| Qualité des ingrédients et produits | Résolution interne, notamment par déplacement dans les identifiants de qualité. | API natives `get_ingredient_quality` / `get_product_quality` pour les vraies recettes. |
| Quantités de produits | Formule interne de productivité. | `get_product_amount` pour les recettes natives, avant réduction des flux. |
| Moteurs | Flux qualifiés branchés sur les trois moteurs ; objets libres gaussiens convertis en `SimpleItem`. | Support des flux qualifiés volontairement limité à Simplex, avec diagnostic pour les autres moteurs. |
| Importations et surplus | Politique Simplex héritée, avec importations d’intermédiaires cycliques. | Contraintes explicites par flux et qualité, plus pondérations amont. |
| Parcours utilisateur | Badges, sélecteurs, vue compacte, curseur et signaux adaptés. | Parcours propres au fork, avec sélecteurs avancés et actions déjà développés. |
| Validation dans le dépôt examiné | `tests/run.sh` désactive encore Quality et Space Age ; les tests de qualité d’équipements ne démontrent pas ces flux. | Suite dédiée aux flux qualifiés et essais natifs consignés dans nos documents ; non relancés pour cette étude. |

L’[API officielle des qualités](https://lua-api.factorio.com/latest/classes/LuaQualityPrototype.html) précise que fournir une force limite les tirages aux qualités débloquées ; sans force, toutes sont considérées débloquées. La fonction manuelle examinée dans #921 ne reçoit pas la force. **Le respect des déblocages est donc un point concret à vérifier avant toute adoption**, y compris en jeu officiel. Les API natives évitent aussi d’avoir à redéfinir les règles particulières de chaque produit.

L’extension aux trois moteurs est un apport utile à étudier, mais son branchement ne prouve pas la justesse de tous les scénarios : boucles, priorités, catalyseurs, contraintes impossibles et sous-étages doivent être validés séparément. Une restriction volontaire et affichée de notre branche n’est pas équivalente à une capacité manquante par accident.

**Recommandation : conserver notre calcul natif et nos contraintes ; reprendre éventuellement le travail sur les objets libres gaussiens comme un lot ciblé.** Ensuite seulement, étendre les contrats et les tests au Gaussien puis au séquentiel. Les différences de clés, de migrations et d’interactions rendent une fusion générale peu pertinente. Ce constat actualise l’[analyse initiale](01-analyse-qualite.md), qui examinait la branche publique avant l’ouverture de cette PR.

## 6. Autres mécanismes officiels qui changent les calculs

Les points suivants sont des limites de modèle ou des exigences de vérification ; ils ne sont pas tous des beugues démontrés dans le code actuel.

| Mécanisme | Conséquence pour FP | Référence / rapprochement |
| --- | --- | --- |
| **Fraicheur de la science agricole** | Le rendement scientifique dépend de la fraicheur à l’arrivée au laboratoire, indépendamment du seul débit d’objets. Prévoir un paramètre explicite avant d’envisager une simulation complète du transport. | [Mécanismes de péremption](https://wiki.factorio.com/Spoilage_mechanics) ; pas de ticket dédié identifié dans le corpus ouvert. |
| Péremption pendant transport et attente | Une recette de décomposition volontaire représente une transformation, pas automatiquement les pertes de tout le réseau. Temps de séjour et stocks influencent le rendement. | Même source ; ne pas appliquer un pourcentage arbitraire universel. |
| Fraicheur d’un carburant biologique | La fraicheur ne réduit pas sa valeur énergétique avant péremption. Il ne faut donc pas appliquer le coefficient de science agricole au carburant. | Même source officielle. |
| Astéroïdes | L’approvisionnement dépend de l’orbite ou du trajet, puis des possibilités de collecte ; les recettes de concassage seules ne suffisent pas. | [#705](https://github.com/ClaudeMetz/FactoryPlanner/issues/705), [collecteur d’astéroïdes](https://wiki.factorio.com/Asteroid_collector). |
| Propulsion des plateformes | Le débit consommé et la poussée dépendent du fonctionnement des propulseurs. Le temps de trajet modifie à son tour production solaire, astéroïdes et péremption. | [ThrusterPrototype](https://lua-api.factorio.com/latest/prototypes/ThrusterPrototype.html). Le [wiki des propulseurs](https://wiki.factorio.com/Thruster) avertit que sa section générale reste en 2.0 : ne pas reprendre ses équations pour la 2.1 sans validation. |
| Transport entre planètes | Besoins en lancements, capacité de chargement, disponibilité des trajets, délais et stocks ne se déduisent pas d’un simple transfert de débit. | [#879](https://github.com/ClaudeMetz/FactoryPlanner/issues/879) traite le transfert entre districts, sans promettre toute cette simulation. |
| Destruction des excédents | Jeter dans l’espace ou la lave constitue un débouché distinct ; un surplus affiché n’est pas une destruction réellement planifiée. | [#780](https://github.com/ClaudeMetz/FactoryPlanner/issues/780). |
| Fluides à températures différentes | Température et énergie utilisable influencent chaudières, turbines et fusion. Préserver leur identité ne signifie pas résoudre automatiquement tous les mélanges thermiques. | [GeneratorPrototype](https://lua-api.factorio.com/latest/prototypes/GeneratorPrototype.html), [système des fluides](https://wiki.factorio.com/Fluid_system). |
| Productivité et qualité | Respecter les portions exclues, plafonds et effets de recherche ; travailler sur les coefficients natifs avant compensation des catalyseurs. Une quantité espérée ne garantit pas un résultat à court terme. | [LuaRecipePrototype](https://lua-api.factorio.com/latest/classes/LuaRecipePrototype.html), [qualité](https://wiki.factorio.com/Quality). |
| Diffuseurs | Le profil d’effet dépend du nombre reçu ; le partage et la consommation doivent rester cohérents avec la disposition supposée. | [BeaconPrototype](https://lua-api.factorio.com/latest/prototypes/BeaconPrototype.html). |
| Extraction | Productivité minière, épuisement des ressources et débit d’une réserve réelle sont distincts. Un calcul de régime constant ne prévoit pas seul la durée de vie d’un gisement. | [#79](https://github.com/ClaudeMetz/FactoryPlanner/issues/79), [API des foreuses](https://lua-api.factorio.com/latest/prototypes/MiningDrillPrototype.html). |
| Machines, logistique et secours | Machines fractionnaires, activité intermittente, débit des bras, circuits et buffers demandent des hypothèses supplémentaires. Un bilan de recettes réalisable ne constitue pas une validation de construction. | [#508](https://github.com/ClaudeMetz/FactoryPlanner/issues/508), [#65](https://github.com/ClaudeMetz/FactoryPlanner/issues/65). |

Le code local génère déjà des recettes d’extraction, d’agriculture, de décomposition, de recherche et de lancement. Ces familles ne sont donc pas à considérer comme entièrement absentes. Les limites ci-dessus portent sur leur contexte temporel, spatial et logistique, ou sur les sources encore non générées.

## 7. Ordre de travail proposé

| Ordre | Lot | Résultat attendu |
| --- | --- | --- |
| **1** | Contraintes par entrées à partir de #919 | Saisir une disponibilité, un plafond ou une consommation obligatoire ; combiner avec des sorties quand le moteur le permet ; conserver qualité et sauvegardes. |
| **2** | Sous-produit → carburant, #806 | Trouver un consommateur compatible, le préconfigurer et dimensionner son usage avec les contraintes précédentes ; rendre les surplus restants visibles. |
| **3** | Chaleur commune, tours chauffantes et nucléaire, #798 / #689 | Fermer les bilans combustible → chaleur → vapeur/électricité/chauffage et récupérer les résidus. Configuration de voisinage explicite. |
| **4** | Fusion officielle, #800 | Fermer la boucle plasma/refroidissement avec puissance nette et auxiliaires. |
| **5** | Fraicheur de la science et pertes choisies | Rendre explicites les hypothèses de fraicheur et de rendement avant une éventuelle simulation temporelle. |
| **6** | Qualité dans le Gaussien, puis séquentiel | Étudier les apports ciblés de #921 en conservant notre oracle natif. |
| **7** | Solaire/foudre, surfaces et transferts | Production moyenne puis dimensionnement du stockage ; approvisionnement et échanges planétaires comme lots distincts. |

Les améliorations UX les plus directement utiles à ces lots sont la navigation vers les producteurs et consommateurs d’un flux (#881, #583, #164), les valeurs de carburant (#664), les objectifs activables (#907), la propagation des réglages (#784 / #891) et les liens demande/usine du district (#878). La création automatique de chaines (#94) et la refonte du séquentiel par graphe (#844) peuvent attendre : elles ne sont pas nécessaires pour rendre les bilans précédents exprimables.

Avant le premier lot d’interface, valider une maquette compacte et des exemples calculés : une entrée plafonnée, un surplus à consommer intégralement et une demande incompatible. Les changements proposés ici restent une étude ; aucune PR distante, aucun ticket et aucune modification du programme ne sont créés par ce rapport.

## 8. Inventaire exhaustif des issues ouvertes

Chaque issue ouverte apparait une seule fois ci-dessous. Un exemple provenant d’un mod ne conduit pas à exclure une amélioration générique qui sert aussi le jeu officiel. La catégorie « hors périmètre » vise les intégrations propres aux mods tiers ; les travaux internes et documentaires sont recensés séparément des besoins de modélisation.

### Solveurs et contraintes

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#87 — Input-based solving](https://github.com/ClaudeMetz/FactoryPlanner/issues/87) | Calcul à partir des disponibilités ; PR #919 partielle. |
| [#840 — Solver Improvement Roadmap](https://github.com/ClaudeMetz/FactoryPlanner/issues/840) | Feuille de route à relire avec ses travaux déjà livrés. |
| [#843 — Drop byproduct categorisation](https://github.com/ClaudeMetz/FactoryPlanner/issues/843) | Produits/ingrédients, fraction consommée et excédents. |
| [#844 — Graph-based sequential solver](https://github.com/ClaudeMetz/FactoryPlanner/issues/844) | Refonte exploratoire du séquentiel par graphe. |
| [#338 — Topological recipe ordering](https://github.com/ClaudeMetz/FactoryPlanner/issues/338) | Ordre topologique ; PR #822 en brouillon. |
| [#702 — 2 products in exact ratio needed yet one of them is treated as a "byproduct" and an "unrestricted item".](https://github.com/ClaudeMetz/FactoryPlanner/issues/702) | Dépendances et produits dans un rapport exact ; exemple moddé, problème matriciel générique. |
| [#418 — Restore fuctionality to set exact limit output of product or ingredient](https://github.com/ClaudeMetz/FactoryPlanner/issues/418) | Modification directe des quantités, à revoir avec les contraintes. |
| [#918 — Please re-add the functionality to specify a number of machines for a recipe](https://github.com/ClaudeMetz/FactoryPlanner/issues/918) | Quantité de machines sur une ligne ; objectif par machines déjà disponible sur les produits. |
| [#508 — Button to find the smallest build that is ratio'd perfectly.](https://github.com/ClaudeMetz/FactoryPlanner/issues/508) | Rapports de machines entiers ; problème distinct des seuls débits moyens. |
| [#925 — Subfloor as Modules](https://github.com/ClaudeMetz/FactoryPlanner/issues/925) | Affichage de sous-étages comme blocs répétés ; exemple moddé, usage générique. |
| [#912 — Cache floor results](https://github.com/ClaudeMetz/FactoryPlanner/issues/912) | Cache par étage ; invalidation nécessaire après changements de recherches. |

### Énergie, qualité et limites physiques

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#806 — Recipe picker (consume mode): Recipes that can use the selected item as fuel are not filtered in](https://github.com/ClaudeMetz/FactoryPlanner/issues/806) | Trouver les recettes dont une machine utilise le surplus comme carburant. |
| [#798 — Support for reactor recipes](https://github.com/ClaudeMetz/FactoryPlanner/issues/798) | Nucléaire et tours chauffantes ; voisinage et chaleur commune. |
| [#799 — Support for solar-panel and lightning-attractor](https://github.com/ClaudeMetz/FactoryPlanner/issues/799) | Solaire et foudre ; paramètres de surface et stockage à distinguer. |
| [#800 — Support for fusion-reactor / fusion-generator recipes](https://github.com/ClaudeMetz/FactoryPlanner/issues/800) | Fusion et boucle de refroidissement. |
| [#689 — `depleted uranium fuel cell` reports "no existing recipe can produce this item"](https://github.com/ClaudeMetz/FactoryPlanner/issues/689) | Produits issus de la combustion, notamment cellules usées ; exemple K2, besoin officiel également. |
| [#664 — Show fuel values with ingredient details](https://github.com/ClaudeMetz/FactoryPlanner/issues/664) | Valeur énergétique des carburants et lisibilité des bilans. |
| [#705 — Add recipes for asteroid grabbers with correct ratios for each orbit/path, but no machine counts](https://github.com/ClaudeMetz/FactoryPlanner/issues/705) | Astéroïdes disponibles par orbite/trajet ; pas seulement les recettes de concassage. |
| [#780 — Pseudo-recipe for dumping items into space/lava](https://github.com/ClaudeMetz/FactoryPlanner/issues/780) | Débouché de destruction dans la lave ou l’espace. |
| [#576 — Quality calculations](https://github.com/ClaudeMetz/FactoryPlanner/issues/576) | Présentation et calcul de la qualité ; PR #921. |
| [#577 — Treat and track quality items as separate products](https://github.com/ClaudeMetz/FactoryPlanner/issues/577) | Identité et réutilisation des produits de qualités différentes ; PR #921. |
| [#536 — Link districts to real surfaces](https://github.com/ClaudeMetz/FactoryPlanner/issues/536) | Associer un district à une surface réelle pour ses propriétés effectives. |
| [#558 — Helmod's advantages](https://github.com/ClaudeMetz/FactoryPlanner/issues/558) | Comparatif historique avec Helmod ; plusieurs éléments déjà réalisés. |

### Organisation et navigation

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#922 — Support Factory folders](https://github.com/ClaudeMetz/FactoryPlanner/issues/922) | Dossiers pour organiser les usines. |
| [#881 — Present relevant factories for district items](https://github.com/ClaudeMetz/FactoryPlanner/issues/881) | Ouvrir les usines productrices/consommatrices depuis un flux du district. |
| [#880 — Allow excluding Factory input/output from District](https://github.com/ClaudeMetz/FactoryPlanner/issues/880) | Exclure une usine des totaux du district. |
| [#879 — Allow district to district transfer](https://github.com/ClaudeMetz/FactoryPlanner/issues/879) | Transferts entre districts ; transport physique plus large que le simple bilan. |
| [#878 — Enable link between factory products and district ingredients](https://github.com/ClaudeMetz/FactoryPlanner/issues/878) | Lier explicitement la demande du district à un objectif d’usine. |
| [#877 — Implement recipe browser](https://github.com/ClaudeMetz/FactoryPlanner/issues/877) | Navigateur de recettes connecté à la planification. |
| [#876 — Develop recipe distance algorithm](https://github.com/ClaudeMetz/FactoryPlanner/issues/876) | Distance depuis les technologies actuelles ; aide au choix des recettes. |
| [#498 — Redesign District interaction](https://github.com/ClaudeMetz/FactoryPlanner/issues/498) | Repenser la navigation et les actions des districts. |
| [#583 — Highlight other instances of the same material in "Factory" view](https://github.com/ClaudeMetz/FactoryPlanner/issues/583) | Repérer les autres usages du même objet dans le plan. |
| [#164 — Search function](https://github.com/ClaudeMetz/FactoryPlanner/issues/164) | Recherche dans les grandes usines. |
| [#78 — Multiplayer Cooperation](https://github.com/ClaudeMetz/FactoryPlanner/issues/78) | Coopération multijoueur et plans partagés ; générique mais secondaire ici. |

### Configuration et interactions

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#907 — Add toggle for products](https://github.com/ClaudeMetz/FactoryPlanner/issues/907) | Activer/désactiver des objectifs pour comparer des scénarios. |
| [#906 — Add Q support to item and maybe recipe picker. Factoriopedia too probably](https://github.com/ClaudeMetz/FactoryPlanner/issues/906) | Raccourci Q dans les sélecteurs et éventuellement Factoriopédia. |
| [#891 — Implement support for upgrade planners](https://github.com/ClaudeMetz/FactoryPlanner/issues/891) | Appliquer un planificateur de mise à niveau aux configurations. |
| [#885 — Add GUI interaction sounds where they are missing](https://github.com/ClaudeMetz/FactoryPlanner/issues/885) | Compléter les sons des interactions. |
| [#784 — Add action to propagate machine/beacon defaults to the whole factory/district/realm](https://github.com/ClaudeMetz/FactoryPlanner/issues/784) | Propager les réglages aux usines, districts ou à l’ensemble. |
| [#783 — Have preferences export include any prototype-related data](https://github.com/ClaudeMetz/FactoryPlanner/issues/783) | Exporter les préférences contenant des références de prototypes. |
| [#680 — Add machine defaults per district](https://github.com/ClaudeMetz/FactoryPlanner/issues/680) | Réglages de machines par district ; pertinent aussi entre planètes officielles. |
| [#642 — Implement setting filters on cursor entities for more entity types](https://github.com/ClaudeMetz/FactoryPlanner/issues/642) | Étendre la configuration des filtres depuis les objets sélectionnés. |
| [#343 — Show which planets an incompatible recipe can be crafted on](https://github.com/ClaudeMetz/FactoryPlanner/issues/343) | Indiquer les planètes compatibles ; PR #897 liée. |
| [#102 — Selector for importing existing factory](https://github.com/ClaudeMetz/FactoryPlanner/issues/102) | Importer une construction réelle ou un plan ; ordre, machines et carburants à retrouver. |
| [#99 — Recipe picker defaults](https://github.com/ClaudeMetz/FactoryPlanner/issues/99) | Recettes préférées dans le sélecteur. |
| [#98 — Selection-based line modifiers](https://github.com/ClaudeMetz/FactoryPlanner/issues/98) | Actions groupées sur une sélection de lignes. |
| [#94 — Auto-chain recipes](https://github.com/ClaudeMetz/FactoryPlanner/issues/94) | Ajouter automatiquement une chaine, en traitant les choix ambigus. |
| [#68 — Undo/Redo](https://github.com/ClaudeMetz/FactoryPlanner/issues/68) | Annuler/rétablir les actions. |
| [#65 — Production verifier](https://github.com/ClaudeMetz/FactoryPlanner/issues/65) | Comparer le plan avec une construction réelle. |
| [#79 — Ore/oil utility](https://github.com/ClaudeMetz/FactoryPlanner/issues/79) | Rattacher le besoin à des gisements et à leur débit réel. |
| [#389 — Sushi belt utility](https://github.com/ClaudeMetz/FactoryPlanner/issues/389) | Aide à la configuration des tapis à objets mélangés. |

### Travaux transversaux secondaires

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#707 — Migrate prototype renames automatically for users](https://github.com/ClaudeMetz/FactoryPlanner/issues/707) | Migration automatique des renommages ; robustesse des plans. |
| [#331 — Give prototypes a unified ID space](https://github.com/ClaudeMetz/FactoryPlanner/issues/331) | Identifiants unifiés de prototypes ; chantier interne, pas capacité de calcul en soi. |
| [#347 — Update screenshots to incorporate SA stuff](https://github.com/ClaudeMetz/FactoryPlanner/issues/347) | Actualisation des captures de présentation Space Age. |
| [#59 — It would be fun to collect usage data](https://github.com/ClaudeMetz/FactoryPlanner/issues/59) | Collecte facultative de données d’usage ; pas un manque de modélisation. |
| [#51 — Reduce global clutter even further](https://github.com/ClaudeMetz/FactoryPlanner/issues/51) | Réduction des variables globales ; entretien interne. |

### Compatibilités de mods tiers hors périmètre

| Issue | Lecture pour le jeu officiel |
| --- | --- |
| [#863 — Maraxsis compat](https://github.com/ClaudeMetz/FactoryPlanner/issues/863) | Maraxsis et ses surfaces. |
| [#849 — Implement support for Py scripted power](https://github.com/ClaudeMetz/FactoryPlanner/issues/849) | Production énergétique scriptée de pYanodon. |
| [#832 — Implement integration for SE's scripted resource generation](https://github.com/ClaudeMetz/FactoryPlanner/issues/832) | Ressources créées par scripts de Space Exploration. |
| [#731 — Missing a recipe for mining Moshine multi ore](https://github.com/ClaudeMetz/FactoryPlanner/issues/731) | Extraction du minerai multiple de Moshine. |
| [#723 — Compat with Rigor Module](https://github.com/ClaudeMetz/FactoryPlanner/issues/723) | Effet du mod Rigor Module. |


## 9. PR ouvertes recensées

| PR | Statut relevé | Pertinence |
| --- | --- | --- |
| [#921 — Implement quality](https://github.com/ClaudeMetz/FactoryPlanner/pull/921) | Brouillon | Comparaison détaillée en section 5. |
| [#919 — Input-based solving](https://github.com/ClaudeMetz/FactoryPlanner/pull/919) | Ouverte, non brouillon | Préparation des moteurs ; interface et raccordement incomplets. |
| [#897 — Simplify location compatibility calculation](https://github.com/ClaudeMetz/FactoryPlanner/pull/897) | Ouverte, non brouillon | Prépare une meilleure indication de compatibilité planète/recette/machine, #343. |
| [#822 — Implement topological sorting](https://github.com/ClaudeMetz/FactoryPlanner/pull/822) | Brouillon | Tri des lignes ; itération différée par le mainteneur. |
| [#900 — Fix planning for Maraxsis fishing towers](https://github.com/ClaudeMetz/FactoryPlanner/pull/900) | Ouverte, non brouillon | Compatibilité de mod hors périmètre ; son mécanisme de listes de mods par suite pourrait servir aux essais officiels Quality/Space Age. |

## 10. Limites et validation à prévoir

Les états GitHub sont ceux du relevé daté et peuvent évoluer. La comparaison des PR est statique ; elle ne vaut ni validation native de leurs résultats, ni avis de fusion. Notre implémentation est comparée à son état source identifié, pas à l’archive réellement chargée dans la partie personnelle.

Les premières preuves à construire lors d’une implémentation sont : plafonds impossibles à contourner par un autre import, consommation intégrale d’un combustible, carburants de qualités différentes, mélange d’entrées et de sorties, choix entre recettes alternatives, transfert parent/sous-étage, cycle électrique autosuffisant, réacteurs voisins contre isolés et rendement de la science agricole. Les quantités de démarrage, les capacités de stockage et les effets de disposition doivent être distingués des débits moyens.

Sources techniques primaires téléchargées : [API des prototypes](https://lua-api.factorio.com/latest/prototype-api.json) et [API d’exécution](https://lua-api.factorio.com/latest/runtime-api.json). Les pages officielles et les tickets sont liés au plus près des conclusions correspondantes.
