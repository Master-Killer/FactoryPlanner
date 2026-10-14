# Fours sans modules et carburants qualifiés dans les sous-étages

## Décision retenue

Conserver le fonctionnement proportionnel des sous-étages et remonter les chaudières au niveau principal. Le solveur reste inchangé. La présentation des sélecteurs sur les machines sans amélioration de qualité est corrigée dans la [version 2.2.17](30-selecteurs-machines-2.2.17.md).

Une [copie importable du plan](examples/carburants-qualite-chaudieres-au-niveau-principal.txt) est fournie. Seules les trois chaudières changent de niveau ; le générateur reste dans son sous-étage. Les recettes, qualités, machines, modules, objectifs et contraintes de flux d’origine sont conservés. Le nom reçoit un suffixe pour distinguer cette copie. Importer le contenu du fichier comme nouveau plan.

## Le sélecteur reste utile sans modules de qualité

Les essais natifs de Factorio 2.1.21 confirment que les fours en pierre et en acier possèdent zéro emplacement de module et n’autorisent pas l’effet qualité. Ils produisent cependant des plaques rares lorsqu’ils reçoivent du minerai rare. Le sélecteur choisit cette qualité d’entrée de la recette : ce réglage doit donc rester accessible. Dans une ligne sans possibilité d’améliorer la qualité, il est déplacé dans la configuration de la machine, en conservant le badge dans le tableau.

Le nouveau test `testQualityFurnaceInputs` fait fonctionner les deux types de four avec du minerai rare et du charbon normal. Il vérifie la présence de plaques rares et l’absence de plaques normales, puis compare au modèle Simplex sans effet qualité et vérifie que le réglage rare reste disponible dans la configuration de la machine. Le test natif des plaques d’acier est limité ici à l’API de recette, qui confirme des ingrédients rares et un produit rare ; l’oracle de cuisson réelle porte sur les plaques de fer dans les deux types de four.

Les recettes natives `casting-iron` et `casting-steel` signalent déjà `can_set_quality=false` ; le tableau utilise cette propriété pour conditionner le sélecteur. La qualité du carburant se règle séparément de celle de la recette.

## Cause du choix des carburants

Dans l’export utilisateur, le sous-étage d’électricité contient un générateur et trois chaudières : charbon peu commun, charbon rare et combustible solide normal. Le sous-étage est d’abord résolu indépendamment, pour une unité de sa ligne principale, puis ses coefficients sont agrégés dans le plan parent. Il choisit le combustible solide sans connaitre les quantités de charbon qualifié disponibles dans le plan principal. L’étage parent multiplie ensuite ce mélange fixe.

Le transfert des chaudières au niveau principal expose leurs choix au même calcul que la production de charbon. Le générateur peut rester dans son sous-étage avec son rapport fixe vapeur/électricité.

## Reproduction et vérifications

**Méthode et échantillon :** un export utilisateur, deux organisations des mêmes lignes, puis un réimport de la copie corrigée. Les deux sont calculées dans une instance isolée de Factorio 2.1.21 avec les sources commitées de la version 2.2.15 (`6b1e9950`). Les technologies sont débloquées pour rendre les références disponibles et le bonus minier est fixé à zéro. L’export ne contient pas l’état de recherche de la partie : les chiffres ci-dessous illustrent ce scénario, sans reproduire nécessairement les débits personnels.

| Organisation | Charbon peu commun brûlé | Charbon rare brûlé | Combustible solide normal |
| --- | ---: | ---: | ---: |
| Chaudières dans le sous-étage | 0 | 0 | 2,618371 items/s |
| Chaudières au niveau principal | 1,637983 item/s | 0,163798 item/s | 2,017777 items/s |

L’objectif initial reste satisfait dans les deux organisations. La copie corrigée, réimportée dans une nouvelle instance du modèle, consomme bien les deux charbons qualifiés et ne les exporte plus en surplus. Le test vérifie explicitement ces consommations positives et la conservation de l’objectif. Le journal est `.git/quality-validation/qualified-fuel-user-probe.log`.

La suite qualité complète passe également : **22 cas enregistrés dans deux configurations**, chaque couple cas/configuration compté une fois, sans décompter les assertions ni prétendre mesurer une couverture. Son journal est `.git/quality-validation/fp-qualified-fuel-validation-tqnsacl2/run.log`.

Le fichier importable est dérivé directement de l’export utilisateur, sans ajouter les nouveaux réglages de la session parallèle. Une comparaison des lignes vérifie que leurs données sont identiques avant et après le déplacement, et que les objectifs et contraintes sont inchangés.

## Travail parallèle

Les tests utilisent des copies temporaires et des répertoires Factorio uniques. Le travail de l’autre session sur les technologies et la vitesse de recherche est conservé. La modification ultérieure de présentation ne touche que les sélecteurs de qualité, après ses commits. Le commit de test est `d4904484` ; ce lot ajoute uniquement les essais natifs, le diagnostic et la copie du plan.

Aucune partie personnelle n’est chargée ou modifiée. Il n’est pas nécessaire de remplacer une archive du mod pour utiliser cette copie.
