# Plan : blocs à plusieurs sorties et frontières configurables

Date : **1 novembre 2026**. Statut : **implémenté en 2.2.37 après autorisation explicite de l’utilisateur**. Voir le [compte rendu de validation](50-blocs-ajustables-implementation.md).

## Résultat attendu

Conserver un sous-bloc physique « circuits » contenant la fabrication des plaques de cuivre, des circuits verts et des circuits rouges. Ses productions doivent s’ajuster simultanément aux besoins des autres blocs, notamment les fioles vertes et bleues. Les recettes restent dans ce sous-bloc et les produits intermédiaires ne deviennent pas des objectifs de sortie de l’usine.

Réutiliser « Flux du plan » pour configurer les échanges de l’usine et de chaque bloc. Une sortie de bloc est un apport au reste du plan ; ce n’est pas nécessairement une sortie de l’usine.

## État vérifié dans les sources avant implémentation

- `modfiles/backend/calculation/solver.lua` : `solve_floor` calcule les enfants avant leur parent ; `generate_line_data_from_result` transforme chaque résultat enfant en une ligne proportionnelle. `generate_floor_data` ne transmet les contraintes de flux de l’usine qu’au niveau 1.
- `modfiles/backend/calculation/simplex_engine.lua` : `solve_floor` fixe la première ligne d’un sous-étage à une machine pour déterminer ses proportions. Le parent ajuste ensuite l’ensemble du résultat.
- `modfiles/backend/calculation/SimplexTableau.lua` : les fonctions effectives de construction des clés d’objets n’incluent actuellement pas le bloc, malgré les annotations qui mentionnent un identifiant d’étage. Un simple regroupement des lignes ne suffit donc pas à distinguer les frontières.
- `modfiles/ui/main/solver_bar.lua` : les objets sont recherchés dans tout le plan et les politiques sont stockées dans `Factory.simplex_flow_constraints`.
- `modfiles/backend/data/Floor.lua` : les sous-blocs possèdent déjà un solveur, des poids et leur sérialisation ; ils ne possèdent pas de politiques de frontière.
- `docs/13-interface-simplex-2.2.1.md` documente explicitement la conservation du fonctionnement proportionnel des sous-étages.

Ces constats décrivent l’état de départ relevé avant implémentation. Le comportement livré et les essais dans Factorio sont consignés dans le compte rendu de validation.

## Choix de conception

Retenir **un seul problème simplex pour le plan, avec un bilan distinct par bloc et des transferts entre chaque enfant et son parent**. Réutiliser le calcul des coefficients des recettes et le tableau simplex existants ; ne pas créer un second moteur numérique.

Deux solutions ont été considérées :

| Solution | Décision |
| --- | --- |
| Regrouper toutes les recettes dans un bilan unique et conserver uniquement leur classement visuel | Insuffisant : ne permet pas d’interdire un apport dans un bloc particulier. |
| Résoudre ensemble les recettes avec des bilans par bloc et des frontières configurables | Retenue : représente les limites physiques demandées, y compris dans une hiérarchie imbriquée. |

Ne pas commencer par une résolution itérative des sous-blocs indépendants : elle ajouterait des problèmes de convergence et de coordination qui ne sont pas nécessaires à ce modèle linéaire.

### Compatibilité et activation

- Ajouter au plan un choix explicite de calcul des sous-blocs : **Proportionnel** / **Blocs à sorties ajustables**. Ces libellés sont proposés et devront être vérifiés dans une maquette.
- Conserver le mode proportionnel pour tous les plans existants, y compris après import. Ne pas modifier silencieusement leurs résultats.
- Le nouveau mode utilise Simplex sur tout le plan. Le séquentiel et le gaussien restent disponibles dans le fonctionnement existant ; leur mélange avec des blocs ajustables est hors du premier périmètre.
- Avant activation, indiquer que le calcul sera commun et que les solveurs individuels ne seront plus utilisés. Conserver leurs choix pour un retour au mode proportionnel ; ne pas afficher ces choix comme actifs dans le nouveau mode.
- Conserver les politiques locales lors d’un retour au mode proportionnel, mais les présenter comme inactives. Empêcher leur application partielle ou silencieuse.
- Conserver les états d’activation enregistrés sans les réécrire lors d’un changement de mode. Annoncer que le retour au mode proportionnel rétablit le rôle particulier de la première recette : sa désactivation peut alors exclure le bloc entier. La réversibilité garantit la conservation des réglages, pas des résultats identiques entre les deux modes.
- L’activation doit être réversible sans déplacer de recette. Vérifier la compatibilité des contraintes propres aux plateformes avant d’autoriser leur conversion ; ne pas activer un cas non validé.

## Modèle mathématique

Pour chaque recette active, conserver une variable de nombre de machines et ses coefficients actuels : vitesse, productivité, qualité, combustible et autres contributions déjà modélisées.

Pour chaque couple **bloc / objet**, écrire :

`production locale − consommation locale + entrées du parent − sorties vers le parent + sorties des enfants − entrées des enfants = 0`

Les termes « locale » concernent les recettes directement contenues dans le bloc. Les recettes des descendants ne sont pas ajoutées une seconde fois : leurs échanges passent par les frontières successives. Chaque transfert figure avec des signes opposés dans les deux bilans qu’il relie.

Au niveau racine, le parent est remplacé par l’extérieur de l’usine. Les objectifs de production et les ingrédients limités conservent leur rôle existant ; les objectifs finaux restent distincts des excédents autorisés.

### Règles de frontière

| Mode | Entrée autorisée | Sortie autorisée |
| --- | --- | --- |
| Contraint | Non | Non |
| Libre | Oui | Oui |
| Apport uniquement | Oui | Non |
| Sortie uniquement | Non | Oui |
| Règles par défaut | Selon les ingrédients présents dans le bloc et ses descendants | Selon les produits présents dans le bloc et ses descendants |

Déterminer les autorisations par défaut à partir des recettes effectivement disponibles pour le calcul : actives, utilisables et sans bloc ancêtre désactivé. Une recette inactive ne doit pas, à elle seule, autoriser un apport ou un excédent. Conserver les politiques explicites enregistrées et laisser les objets inactifs consultables dans l’interface.

Au niveau du plan entier, conserver les règles actuelles et les libellés existants. Au niveau d’un bloc, proposer « Entrée uniquement » / « Sortie uniquement » pour éviter de confondre une sortie utile avec un excédent global.

Au niveau de l’usine, les colonnes du tableau concernent les apports extérieurs et les excédents, pas les objectifs finaux explicites. « Contraint » signifie donc **aucun apport extérieur ni excédent ; les objectifs finaux restent autorisés**. Le moteur actuel distingue les variables d’excédent (`export`) des variables d’objectif final (`output`) : conserver cette distinction.

Les règles sont **locales à chaque frontière**, sans héritage implicite. « Circuits verts contraints » au niveau de l’usine interdit leur apport extérieur et leur sortie en excédent, mais autorise leurs échanges entre blocs et la livraison d’un objectif final explicite. « Contraint » dans un bloc interdit toute entrée et toute sortie à sa frontière : ce n’est pas le réglage à utiliser pour un bloc fournisseur. Un objectif final de l’usine ne permet pas de contourner une frontière de bloc fermée.

Conserver l’identité complète des flux : type, prototype, qualité et conventions existantes pour les températures des fluides. Deux qualités d’un circuit ne s’équilibrent jamais entre elles.

### Objectif, bornes et contraintes

- Préserver la priorité des objectifs finaux et la vérification qu’ils sont effectivement satisfaits. L’absence d’erreur numérique ne suffit pas à déclarer le plan résolu.
- Ne pas facturer un transfert interne comme un nouvel import extérieur : cela favoriserait artificiellement certaines profondeurs de classement.
- Les contraintes sont le mécanisme de référence pour configurer les choix du solveur. Les poids configurables constituent une solution alternative conservée pour compatibilité ; leur application aux frontières du nouveau mode n’est pas une exigence. S’ils compliquent le problème commun, compromettent la neutralité des transferts ou interfèrent avec les contraintes, les désactiver dans ce mode plutôt que d’adapter le modèle pour les préserver. Conserver leurs valeurs enregistrées pour le retour au mode proportionnel et les présenter comme inactifs lorsqu’ils sont désactivés. Cette décision concerne les poids configurables, pas la fonction objectif nécessaire au solveur ni la priorité des objectifs finaux.
- Éviter les transferts opposés artificiels : supprimer les directions interdites dès la construction ; pour un flux libre, restituer un échange net canonique et vérifier à nouveau tous les bilans. Ne pas ajouter une pénalité arbitraire qui modifierait les choix de production.
- Supprimer, uniquement dans le nouveau mode, la fixation automatique à une machine de la recette qui définit le sous-bloc. Elle reste la recette représentative dans l’interface, sans imposer les proportions des autres sorties.
- Dans le nouveau mode, séparer l’activation du bloc de celle de ses recettes selon les règles ci-dessous. La première recette ne commande plus l’activation du bloc. Conserver le fonctionnement actuel en mode proportionnel.
- Appliquer les nombres de machines explicitement demandés aux vraies lignes concernées. Préserver la résolution actuelle des objectifs définis par machines ; ne pas inventer un nombre de machines unique représentant tout un bloc.
- Étudier les directions sans borne et les solutions multiples. Ne pas présenter une répartition particulière entre fournisseurs équivalents comme une règle garantie.

## Interface proposée

### Réutilisation de « Flux du plan »

Ajouter un sélecteur de portée à la barre existante : **Plan entier / Bloc courant**. Afficher le chemin du bloc courant ; au niveau racine, seule la portée globale est utile. Dans un sous-bloc, sélectionner le bloc courant par défaut.

Conserver les icônes, la recherche, les filtres et les interactions immédiates. Limiter les objets proposés à ceux présents dans la portée sélectionnée et ses descendants, en conservant les réglages devenus inactifs. Séparer l’état de sélection et de recherche par portée pour ne pas éditer accidentellement un autre objet après navigation.

Le résultat doit annoncer sa frontière : **« Sortie du bloc : …/s »**, **« Entrée du bloc : …/s »** ou **« Échange avec le reste du plan : nul »**. En portée globale, conserver le vocabulaire d’apport externe et d’excédent. En cas d’échec, ne pas réafficher un ancien débit comme résultat courant.

### Produits et ingrédients des blocs

- Afficher les sorties et entrées nettes du bloc dans les surfaces existantes, repliées et ouvertes.
- Dimensionner les machines recette par recette ; agréger ensuite effectifs, énergie et autres totaux sans facteur commun de sous-bloc.
- Conserver les unités et le mode quantité totale du plan.
- Ne pas ajouter de saisie de débit obligatoire pour une sortie intermédiaire : la consommation des autres blocs la détermine.
- Ne pas créer de choix de fournisseur, de liaison manuelle entre chaque paire de blocs, ni de configuration de convoyeurs dans cette première version. Les échanges utilisent le parent commun ; le modèle ne garantit pas un itinéraire physique entre deux fournisseurs autorisés.

### Activation indépendante des blocs et des recettes

Choix retenu : proposer simultanément les deux actions, selon leur cible, sans ajouter un réglage de comportement.

- Sur la ligne du bloc replié, la commande active ou désactive le bloc entier, avec les libellés « Activer le bloc » / « Désactiver le bloc ».
- Sur une recette à l’intérieur du bloc, la commande ne modifie que cette recette, y compris lorsqu’il s’agit de la première, avec les libellés « Activer la recette » / « Désactiver la recette ».
- Le bloc possède un état d’activation propre et persistant. Sa désactivation exclut ses recettes et ses descendants du calcul sans modifier leurs états individuels. Sa réactivation retrouve donc les réglages précédents ; un descendant désactivé individuellement reste désactivé.
- Une recette participe au calcul uniquement si elle est active, utilisable et si tous ses blocs ancêtres sont actifs. La première recette conserve son rôle représentatif, mais sa désactivation ou son incompatibilité n’exclut plus les autres recettes du bloc. Toute demande devenue impossible à satisfaire reste signalée comme telle.
- Distinguer visuellement une recette désactivée individuellement d’une recette suspendue par un bloc ancêtre. Replier ou ouvrir le bloc ne change aucun état d’activation.

Exemple de validation : désactiver les circuits rouges laisse les recettes de verts et de cuivre disponibles. Désactiver ensuite le bloc circuits suspend tout le bloc. Le réactiver rend à nouveau les verts et le cuivre disponibles, tandis que les rouges restent désactivés.

Ces règles concernent le mode « Blocs à sorties ajustables ». Prévoir la persistance et la copie de l’état propre du bloc, ainsi qu’un test de passage entre modes sans perte des états enregistrés ; conserver la sémantique existante en mode proportionnel.

### Configuration du cas demandé

| Portée | Objet | Réglage |
| --- | --- | --- |
| Plan entier | Circuits verts | Contraint |
| Plan entier | Circuits rouges | Contraint |
| Plan entier | Plaques de cuivre | Contraint |
| Bloc circuits | Circuits verts | Sortie uniquement |
| Bloc circuits | Circuits rouges | Sortie uniquement |
| Bloc circuits | Plaques de cuivre | Sortie uniquement |
| Bloc fioles vertes | Circuits verts | Entrée autorisée selon les règles par défaut |

Le cuivre brut ou les autres matières nécessaires restent des entrées autorisées selon les recettes du bloc. Si l’usine doit aussi exporter des circuits ou des plaques, un objectif final peut être ajouté séparément ; cela n’est pas nécessaire pour l’alimentation interne.

Avant de coder l’interface, présenter une maquette compacte de la barre dans les deux portées et un tableau de résultats réels issu du prototype de calcul. Valider ensuite le rendu dans Factorio, en français et en anglais, avec blocs imbriqués et qualités.

## Étapes de réalisation et conditions de passage

| Étape | Travaux | Condition de passage |
| --- | --- | --- |
| 1. Cas de référence et maquette | Construire un petit plan déterministe représentant circuits, cuivre et consommateurs ; fixer les bilans attendus ; maquetter le sélecteur de portée. | Les besoins et règles sont vérifiables sans dépendre d’un calcul opaque ; la proposition d’interface est validée. |
| 2. Données et compatibilité | Ajouter le mode du plan, les politiques et l’état d’activation propre de `Floor`, leurs valeurs absentes par défaut, copie, import/export et validation des prototypes. | Un ancien plan garde son comportement ; les nouvelles données survivent à une sauvegarde et à une réouverture. |
| 3. Construction du problème commun | Étendre les clés et la construction du tableau pour les bilans par bloc et les transferts ; reprendre les coefficients des lignes existantes. | Le cas de référence satisfait toutes les demandes sans import global interdit, avec bilans conservés à chaque frontière. |
| 4. Restitution hiérarchique | Répartir les résultats absolus sur les lignes ; reconstruire les bilans des blocs et les totaux ; adapter allocations et caches. | Ouvrir, replier ou déplacer visuellement un bloc ne multiplie pas ses résultats et ne compte aucun flux deux fois. |
| 5. Interface | Ajouter activation du mode, portée et édition locale dans la barre existante ; distinguer les commandes d’activation du bloc et des recettes ainsi que leurs états ; adapter infobulles, erreurs et surfaces de résultats. | Parcours complet vérifié graphiquement, commandes accessibles après échec et absence d’ambigüité entre bloc et usine. |
| 6. Validation et livraison | Exécuter les essais ciblés puis les suites concernées ; mesurer le cout sur un ensemble représentatif ; vérifier sauvegardes et archive finale. | Critères fonctionnels ci-dessous satisfaits et limites documentées avant toute annonce de version disponible. |

Faire des commits limités à chaque étape achevée. L’implémentation a été autorisée explicitement après la mise à jour de ce plan.

## Fichiers et surfaces à examiner lors de l’implémentation

| Surface | Fichiers principaux | Adaptation attendue |
| --- | --- | --- |
| Modèle persistant | `modfiles/backend/data/Factory.lua`, `Floor.lua` | Mode explicite, politiques locales et compatibilité des données. |
| Préparation et restitution | `modfiles/backend/calculation/solver.lua` | Choix du chemin de calcul, coefficients, résultats absolus, agrégats, allocations et invalidation. |
| Problème simplex | `modfiles/backend/calculation/simplex_engine.lua`, `SimplexTableau.lua` | Bilans identifiés par bloc, transferts, lecture des résultats et cache de base compatible. |
| Manipulateur de flux | `modfiles/ui/main/solver_bar.lua` | Portée, recherche, politiques, choix du solveur et diagnostics. |
| Résultats et actions | `modfiles/ui/main/item_boxes.lua`, `production_table.lua`, `production_handler.lua` | Bilans nets, lignes repliées et interactions existantes. |
| Traductions | `modfiles/locale/fr/development.cfg`, équivalent anglais et autres fichiers concernés | Terminologie des frontières et textes de compatibilité. |
| Tests | `tests/suites/solver`, `tests/suites/quality/flows.lua`, suites vues, spatiales et scripts de persistance | Régressions numériques, GUI, données persistantes et interactions spécialisées. |

La liste indique les zones vérifiées ou identifiées ; l’inventaire exact des actions de copie, suppression, fusion et déplacement devra être complété avant les modifications.

## Validation attendue

### Référence fonctionnelle

Utiliser d’abord des recettes synthétiques déterministes, puis un exemple natif Factorio avec qualités. Les chiffres suivants sont une **spécification de test synthétique**, pas une mesure du plan de la capture : si le consommateur demande 3 circuits rouges/s, que chaque rouge consomme 2 verts et que les fioles consomment 5 verts/s, le bloc circuits doit fabriquer **11 verts/s**, dont **5 verts/s sortent du bloc**. Passer la demande des fioles à 8 doit porter cette fabrication à 14 sans changer la sortie rouge. Ajouter une demande indépendante de cuivre doit ajuster sa fabrication sans imposer un rapport fixe avec les circuits.

### Cas à couvrir

- Deux puis trois sorties indépendantes ; demande nulle sur une sortie ; demande modifiée sans déplacement de recettes.
- Aucun import global de circuits verts, tout en autorisant leur sortie du bloc circuits et leur entrée dans le bloc consommateur.
- Dans le cas de référence, interdire aussi les apports extérieurs de circuits rouges et de plaques de cuivre pour vérifier que le bloc circuits fournit effectivement les trois sorties.
- Règles par défaut recalculées après désactivation ou indisponibilité d’une recette ou d’un bloc ; politiques explicites conservées et objets inactifs consultables.
- Objet global « Contraint » avec un objectif final explicite : satisfaire cet objectif sans apport extérieur ni excédent de cet objet. Vérifier séparément qu’une frontière de bloc fermée empêche toujours sa livraison depuis ce bloc.
- Sortie interdite ou recette manquante : diagnostic d’échec, sans débit courant trompeur. Ne pas promettre l’identification automatique de la contrainte responsable sans outil de diagnostic dédié.
- Blocs imbriqués : le transfert traverse toutes les frontières nécessaires ; bloquer une frontière intermédiaire empêche l’échange.
- Deux fournisseurs du même objet ; échanges croisés ; cycles ; absence de création de matière et de transferts opposés artificiels dans le résultat restitué.
- Objets de qualités différentes, sous-produits et recyclage ; fluides et températures prises en charge par le modèle existant ; combustibles et énergie.
- Objectifs par débit, ingrédients limités, nombres de machines imposés, lignes désactivées et sous-blocs vides.
- Activation indépendante : première recette désactivée ou incompatible sans exclusion des autres recettes ; bloc désactivé puis réactivé sans perte des états individuels ; blocs imbriqués ; persistance, duplication et passage entre modes. Vérifier les libellés et les états visuels sur le bloc replié et les recettes à l’intérieur.
- Poids configurables : vérifier leur absence d’effet et leur affichage inactif s’ils sont désactivés dans le nouveau mode, ainsi que la conservation de leurs valeurs au retour au mode proportionnel. S’ils restent actifs, vérifier leur compatibilité avec les contraintes et la neutralité des transferts sans préférence explicite.
- Déplacement de recettes entre blocs ; nouvelle base de calcul après chaque changement de structure ou de politique.
- Quantités totales, unités d’affichage, allocations des besoins, repli et ouverture des blocs.
- Sauvegarde, réouverture, duplication, copier-coller, export/import et disparition d’un prototype ou d’une qualité.
- Anciens plans proportionnels avec les trois solveurs ; retour du nouveau mode vers l’ancien sans perte des choix enregistrés.
- Scénarios spatiaux existants : vérifier le modèle commun ou refuser clairement leur activation tant que leur compatibilité n’est pas démontrée.

Lancer les tests Factorio dans des données utilisateur isolées, toujours avec `--disable-audio`. Ne pas modifier les sauvegardes personnelles. Réutiliser `tests/run.sh` pour les suites ciblées et complètes selon les changements ; utiliser les contrôles de persistance et de paquet existants pour la livraison.

Pour toute mesure de performance, annoncer d’abord le corpus, les dimensions des problèmes, le nombre de répétitions et la méthode. Comparer le calcul numérique et la construction du problème séparément sur les mêmes plans et la même version ; ne pas attribuer au moteur le délai des outils de capture. Aucun gain ni budget chiffré n’est présumé dans ce plan.

## Risques et limites du premier périmètre

- Le tableau commun sera plus grand que chaque tableau local actuel ; mesurer mémoire, temps de construction et résolution avant de généraliser.
- Plusieurs répartitions entre fournisseurs peuvent satisfaire les mêmes contraintes. La conservation des objectifs et les vérifications de frontière priment sur une répartition visuelle particulière ; préserver les poids configurables ne doit pas compliquer le moteur commun.
- Les chemins actuels de restitution multiplient les résultats des enfants ; les conserver tels quels avec des résultats absolus serait incorrect.
- La quantité à produire est calculée, mais l’itinéraire précis, les capacités de transport et l’attribution exclusive d’un fournisseur à un consommateur ne sont pas modélisés.
- Pas de mélange des trois moteurs dans le nouveau mode, pas de nouveau moteur d’optimisation et pas de migration automatique des anciens plans.

Le succès attendu est une configuration inspectable dans laquelle le bloc circuits reste intact, fournit simultanément verts, rouges et cuivre selon les besoins, et respecte les frontières configurées sans objectifs intermédiaires artificiels.
