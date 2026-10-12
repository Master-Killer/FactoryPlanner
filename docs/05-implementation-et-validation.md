# Implémentation et validation

Base : Factory Planner 2.1.18, branche `feature/quality`. Première livraison ciblée : **Simplex uniquement** pour les flux qualifiés.

## Oracle moteur — 12 octobre 2026

Exécution avec **Factorio 2.1.21 mac-arm64**, installation existante, données de test isolées dans `.git/factorio-instances/FactoryPlanner-quality`. Aucun mod installé dans une instance de partie ; les suites utilisent des copies temporaires du mod et la sauvegarde de test du dépôt.

Les suites préexistantes ont passé avant modification des calculs. Le lanceur a été corrigé pour un chemin d’exécutable contenant des espaces et pour le dossier de données d’une application macOS.

La nouvelle suite `quality` active le mod officiel quality. Un contrôle contient six recettes et six machines réelles, avec un effet de qualité garantissant un saut et des probabilités de chaine nulles. Chaque machine a effectué **50 fabrications** avant les assertions au tick 600. Ce protocole déterministe vérifie l’ordre des règles ; il ne mesure pas des probabilités faibles.

| Règle du produit, recette normale | Résultat constaté |
| --- | --- |
| Minimum rare | Épique |
| Maximum normal | Normal |
| Décalage +1 | Rare |
| Décalage −1 | Peu commun |
| Non affecté par le tirage | Normal |
| Aucun ajustement | Peu commun |

Composition confirmée sur ces cas : **résoudre la qualité de base du produit, appliquer le tirage depuis cette qualité, puis borner les sorties**. Le décalage est déjà résolu dans la qualité de base ; il ne faut pas le réappliquer après le tirage. `affected_by_quality=false` conserve la qualité de base sans tirage.

Commande reproductible depuis le dépôt :

```sh
FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio' \
FACTORIO_USERDATA=/private/tmp/fp-quality-no-user-config bash tests/run.sh suite quality
```

Les effets négatifs, chaines disjointes, productivité et recettes synthétiques nécessitent leurs cas supplémentaires. Ce premier résultat ne constitue pas encore le support utilisateur de la qualité.

## Identité et persistance

Les objectifs, références de recettes, résultats simples et objets de district portent maintenant une référence de qualité. Les clés ordinaires restent inchangées ; les clés qualifiées distinguent les flux et préservent les noms contenant des séparateurs. Les bilans de district ne compensent plus deux qualités différentes du même objet.

La suite qualité vérifie l’aller-retour des clés, leur réduction séparée, la sérialisation d’objectifs/recettes, l’import ancien interprété comme normal et l’invalidation d’une qualité explicite disparue. Les suites de bibliothèque et de solveur ordinaires sont utilisées pour la non-régression. Le calcul et les actions d’interface nécessitent encore leurs adaptations.

## Coefficients et Simplex

Les recettes réelles utilisent les méthodes natives pour les quantités moyennes, qualités d’ingrédients, qualités de base des produits et distributions. Les résultats ne sont fusionnés et réduits qu’après leur résolution par qualité. Les produits non affectés, fluides, portions exclues de productivité et produits dupliqués sont couverts par les assertions de coefficients.

Un scénario complet exécuté dans Factorio vérifie une demande d’une unité par seconde d’engrenage peu commun, consommant deux plaques peu communes. Avec un effet qualité de 10 % sans sauts supplémentaires, le Simplex calcule **20 producteurs et un consommateur**, avec **18 plaques normales par seconde de surplus**. Il conserve ce résultat après réordonnancement des lignes.

L’ajout d’un recyclage à rendement moyen de 25 %, avec effet qualité de 25 %, produit les coefficients nets `−0,8125` en normal et `+0,0625` en peu commun. La solution est comparée au calcul algébrique `producteurs = 2 / (0,1 + 0,9 × 0,0625 / 0,8125)` et `recycleurs = producteurs × 0,9 / 0,8125`.

Ces paramètres sont des fixtures de test explicites, pas des réglages optimaux recommandés pour une usine. La suite vérifie aussi l’absence d’importation des intermédiaires, le diagnostic d’une cible impossible, et l’effacement des résultats lors du passage à Gaussien. Les plans de qualité bloquent leur calcul si un étage utilise un autre moteur que Simplex. Les bases en cache sont reconstruites pour éviter une solution obsolète après changement de coefficients ou de recherches.

Les étapes synthétiques, choix de recettes/actions et rendu de l’interface restent à compléter et vérifier.

## Interface et actions

Les objectifs, produits, ingrédients, surplus, vues compactes et districts montrent les badges de qualité. Un sélecteur distinct change la qualité d’entrée d’une recette. Le sélecteur d’objectifs permet plusieurs qualités du même objet et bloque un doublon exact. Les actions de création de recette et de copie conservent la qualité ; le choix de recette tient compte des décalages natifs d’ingrédients/produits.

Le diagnostic de moteur propose une conversion explicite de tous les étages vers Simplex. Les paramètres d’usine proposent l’hypothèse explicite de toutes qualités débloquées, conservée dans les échanges. Le mode ordinaire utilise les recherches de la force et bloque une qualité de recette non débloquée.

Les tests utilisent les vrais éléments GUI et leurs gestionnaires : badge d’objectif, modification de recette indépendante de la machine, refus d’un doublon, sélection d’une autre qualité, conversion de moteur. Les actions de curseur sont vérifiées sur de vrais plans et objets Factorio : signaux de combinateur séparés par qualité, qualité de recette et de machine indépendantes dans un plan, pipette conservant la qualité. Les suites ordinaires ont passé après ces modifications.

**Ces tests vérifient les données et interactions GUI ; le rendu graphique reste à examiner séparément.**

## Contrôle du rendu graphique

Le contrôle graphique a ensuite été exécuté avec `--benchmark-graphics` et les six contrôles de la suite qualité ont passé. Les captures sont issues de Factorio, à la résolution effective **3840 × 2160** ; leur contenu a été inspecté après génération. Le lancement direct depuis le terminal a échoué dans AppKit avant le chargement des mods. Le lancement via macOS a permis la vérification, puis l’application s’est fermée automatiquement.

L’inspection a conduit à séparer, dans un plan qualité, la quantité qui satisfait un objectif et son excédent. Pour deux objectifs de plaques à une unité par seconde chacun, en normal et peu commun, le producteur fournit neuf unités normales et une peu commune : les deux objectifs reçoivent une unité, et les huit unités normales restantes apparaissent comme surplus. Une assertion de non-régression couvre ce cas.

- [Vue principale : objectifs, qualités distinctes et surplus](images/quality/main.png).
- [Édition d’un objectif et sélecteur de qualité](images/quality/picker.png).
- [Vue compacte avec les mêmes flux qualifiés](images/quality/compact.png).

Cette vérification porte sur le scénario de test décrit, pas sur tous les formats d’écran ni sur un grand plan utilisateur.

### Modules des fixtures

Les modules synthétiques de test sont nommés explicitement `Test quality module (+10%)`, `(+25%)` ou `(+100%)`. Ils utilisent l’icône officielle d’un module de qualité. Les premières captures utilisaient à tort une icône de module de vitesse ; elles ont été remplacées pour éviter cette confusion. Les effets numériques de ces fixtures restent distincts des valeurs vanilla.

Une assertion retire réellement le module du producteur : la recette normale ne produit alors plus de plaques peu communes, et l’objectif correspondant devient insatisfait. La réinsertion du module rétablit cette production. Une qualité de recette supérieure conserve en revanche celle des ingrédients ; elle n’implique pas un tirage d’amélioration sans effet qualité.

## Étapes synthétiques

La décomposition est vérifiée sur des objets réels placés dans un coffre : deux lots de 50 objets, en normal et rare, avec un décalage et une borne minimale de qualité. Le résultat du moteur concorde avec les coefficients. Contrairement au tirage d’une recette, le décalage de décomposition s’applique avant les bornes. La durée de décomposition utilise `get_spoil_ticks` pour la qualité d’entrée choisie.

La recherche utilise la capacité native des packs à leur qualité, au lieu de conserver la consommation d’un pack normal. Son résultat reste un pseudo-flux sans qualité. Les coefficients de l’extraction ordinaire sont répartis avec l’effet de qualité, et la ressource abstraite reste sans qualité ; la mine ne possède pas de qualité de recette configurable.

La qualité configurable n’est proposée que sur les recettes natives compatibles et les étapes synthétiques prises en charge. L’amélioration par modules d’une autre étape synthétique est explicitement bloquée, avec résultats effacés. Les cultures, lancements et règles particulières de mods demandent encore leurs références moteur ; elles ne sont pas annoncées comme validées par ces essais.

## Recherches et qualité par défaut

Le déblocage d’une qualité et l’annulation d’une recherche déclenchent désormais la programmation des recalculs, comme les changements de productivité. Un test appelle les deux gestionnaires enregistrés avec une technologie réelle qui possède l’effet `unlock-quality`, puis vérifie les demandes de recalcul. Il ne prétend pas simuler l’interface de recherche.

Le défaut utilisé lors de la lecture d’un ancien plan désigne explicitement `normal`. Une assertion modifie temporairement le premier élément de la liste des qualités et vérifie que cet ordre n’influence plus le défaut.

La suite qualité comporte maintenant huit cas ciblés dans une configuration. La vérification graphique ouvre aussi une machine vanilla avec une recette peu commune, attend son affichage et contrôle qu’elle reste ouverte avant la capture. Les badges observés concordent avec ceux des boutons du mod. Le sélecteur du mod utilise le composant natif `choose-elem-button` de type `quality` ; la capture de la machine ne constitue toutefois pas une vérification du panneau de choix ouvert après clic.

## Échanges et indications de consommation

Les exports portent le marqueur `quality_schema=1`. Cette version refuse un marqueur inconnu avant toute migration ; l’absence de marqueur demeure acceptée pour les exports anciens. Le test couvre un aller-retour réel par chaine d’échange, les qualités d’objectif et le mode futur, le refus d’un format futur, puis l’absence des nouveaux champs interprétée comme normal.

L’interface d’export avertit lorsqu’un plan utilise la qualité ou le mode futur : un ancien Factory Planner peut ignorer silencieusement ces champs. Le marqueur ne peut pas contraindre un lecteur ancien qui ne le connait pas. L’avertissement a été inspecté dans une capture graphique du dialogue d’export.

En vue compacte, le survol groupe désormais les boutons par objet **et qualité**. Le test de survol peu commun échouait avec le regroupement précédent ; il vérifie maintenant que les boutons normaux conservent leur style. Le calcul des quantités d’ingrédients satisfaites utilise également l’identité qualifiée. Un scénario supplémentaire, avec deux besoins externes du même minerai en normal et peu commun, vérifie que leurs déficits restent séparés lorsque cette indication est activée.

La suite qualité couvre ainsi dix cas ciblés dans une configuration. Les captures ne couvrent pas les flux de carburants qualifiés ni toutes les interactions avec les mods.

## Sous-étages proportionnels

Le scénario de chaine avec recyclage est exécuté dans deux configurations supplémentaires : producteur seul dans un sous-étage, puis producteur et recycleur ensemble dans ce sous-étage. Les quantités de machines et la satisfaction de l’objectif concordent avec le calcul algébrique déjà utilisé sur un seul étage. Cette vérification conserve le contrat proportionnel actuel ; elle n’établit pas une optimisation globale de boucles arbitraires réparties entre sous-étages.

## Carburants qualifiés

Un four réel consomme un carburant rare avec résidu défini. Son inventaire de résidus contient des plaques rares, sans plaques normales. Le planificateur conserve désormais cette identité dans la consommation et le résidu, avec des quantités égales. La valeur énergétique utilise le champ natif du carburant ; ce cas ne nécessite pas de multiplicateur de qualité.

Les carburants solides possèdent une référence de qualité, conservée en sérialisation et au collage. Un champ ancien absent signifie normal, une qualité explicite disparue invalide la référence. Le choix utilise le composant natif `item-with-quality` dans le dialogue de machine ; les fluides gardent leur traitement de température sans qualité. Les valeurs par défaut, badges, pipette et actions de création de recette conservent la qualité du carburant.

Le scénario exécute les gestionnaires GUI pour changer la qualité du carburant, enregistrer son défaut, puis ajouter sa production depuis le bouton du carburant. Le Simplex satisfait ensuite entièrement le besoin du bruleur à partir de cette production interne. Une capture du dialogue, avec carburant épique et machine normale, a été inspectée. Ces fixtures ne représentent pas les propriétés énergétiques du charbon vanilla.

La suite qualité comporte onze cas ciblés dans une configuration ; les cas de carburant comprennent les vérifications moteur, modèle, calcul et GUI décrites ci-dessus.

## Détection des exceptions pendant les captures

Une capture différée au tick 642 utilisait le contexte laissé par un autre scénario : la case d’export du plan attendu était absente, provoquant une exception. Le contexte est maintenant rétabli explicitement avant les captures concernées.

Le rapport des assertions était déjà écrit au tick 600, et le lancement macOS retournait un code de succès malgré cette exception ultérieure. Le lanceur inspecte maintenant aussi les erreurs runtime du journal. Pour une exécution graphique complète de la suite qualité, il exige six captures plus récentes que le début de l’exécution : principale, objectif, compacte, machine native, export et carburant. La relance a produit les six nouvelles images et son journal ne contient aucune exception. Un ancien fichier ne suffit donc plus à annoncer une vérification graphique réussie.

## Minage : référence avec foreuses réelles

Le minage avec modules de qualité est un critère obligatoire de la première livraison. Un scénario supplémentaire crée **cinq foreuses réelles**, chacune sur une ressource abondante avec un coffre à sa position native de sortie : foreuse normale sans module, module qualité garantissant l’amélioration, foreuse rare sans module, qualité et productivité combinées, puis module de qualité vanilla.

Les quatre configurations déterministes vérifient la qualité de chaque minerai collecté. Le débit total de chaque configuration est comparé au calcul avec le temps réellement écoulé depuis la création des entités, la vitesse, les effets et la productivité natifs. La tolérance représente au plus deux opérations de minage aux frontières de l’observation ; aucune performance informatique n’est mesurée. Les effets du planificateur concordent avec ceux des foreuses. La configuration vanilla vérifie les effets et le débit total, sans prétendre mesurer sa distribution aléatoire sur ce petit échantillon.

Sans module, les minerais restent normaux, y compris avec une foreuse rare. Avec le module synthétique garantissant l’amélioration, les minerais sont peu communs, y compris les sorties supplémentaires de productivité. La qualité redistribue les produits ; le gisement reste un pseudo-flux sans qualité. Le code de calcul existant passe cette nouvelle comparaison, sans correction de production nécessaire pour ces cas.

La suite qualité comporte désormais douze scénarios dans une configuration. La consommation de ces minerais dans une chaine complète est la vérification suivante.

### Consommation du minerai amélioré dans Simplex

Le même scénario vérifie maintenant une chaine utilisant les prototypes vanilla de foreuse électrique, module de qualité et four électrique. Un objectif de plaques peu communes est alimenté par le minerai peu commun du minage. Les nombres de machines et le surplus de minerai normal sont comparés au bilan algébrique des coefficients natifs ; aucun minerai, quelle que soit sa qualité, n’est importé pour alimenter le four.

Le bilan reste identique après réordonnancement. Une variante demande directement du minerai peu commun : retirer le module de qualité rend cet objectif insatisfait ; restaurer le module rétablit la chaine. Les probabilités de sauts entre qualités restent celles du corpus contrôlé décrit plus haut, et non une mesure statistique de la distribution vanilla.

La [capture de la chaine de minage et de fonderie](images/quality/mining.png) a été générée et inspectée dans Factorio. Le lanceur graphique exige désormais cette septième capture nouvelle et vérifie toujours les exceptions du journal. Le minage avec modules de qualité est donc **implémenté et vérifié sur ces cas**, pas seulement proposé comme étape ultérieure. Les ressources particulières de mods demeurent dans la couverture supplémentaire du lot E.
