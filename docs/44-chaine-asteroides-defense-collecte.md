# Reprendre la chaine astéroïdes → défense → collecte

Conception révisée du 25 octobre 2026. Le parcours utilisateur actuel est décrit dans [la correction 2.2.33](46-collecte-automatique-orbite-trajet.md). La première implémentation de la chaine est livrée en 2.2.32 ; ses fonctions vérifiées et ses limites sont décrites dans [le compte rendu de livraison](45-chaine-spatiale-implementation.md). Le présent document conserve la conception complète, notamment les étapes futures de simulation du trajet.

## Changement de modèle

La source actuelle réunit apparitions, destruction complète et capture dans une seule recette. Le débit de fragments placé dans la colonne Machine rend impossible le dimensionnement distinct des tourelles et des collecteurs. L’estimation ajoutée à côté ne résout pas ce problème de structure.

Le nouveau modèle doit montrer les transformations, leurs machines et leurs consommations dans les colonnes habituelles de Factory Planner. **Le collecteur retrouve une quantité de machines dans la colonne Machine.** Le débit de fragments appartient à la colonne Produits.

Le jeu distingue un petit astéroïde destructible, un fragment flottant et l’objet de fragment récupéré. Les deux derniers ont un nom de prototype identique, mais des types distincts. La chaine doit conserver cette distinction : le collecteur récupère le fragment flottant après destruction du petit astéroïde.

```mermaid
flowchart LR
    H[Astéroïde énorme] -->|Arme + munitions ou énergie| B[3 gros astéroïdes]
    B -->|Arme + munitions ou énergie| M[9 astéroïdes moyens]
    M -->|Arme + munitions ou énergie| S[27 petits astéroïdes]
    S -->|Arme + munitions ou énergie| F[54 fragments flottants]
    F -->|Collecteurs| I[54 objets fragments]
    I -->|Concasseurs| R[Ressources de fabrication]
    R --> P[Combustible et comburant]
    P -->|Propulseurs| T[Poussée]
    T --> V[Déplacement de la plateforme]
    V --> E[Astéroïdes rencontrés selon le parcours]
```

Les nombres représentent une destruction complète de la descendance d’un astéroïde énorme, pour une même matière, sans perte. Chaque recette de fragmentation conserve uniquement ses produits immédiats : le solveur déroule les étapes suivantes.

## Données vérifiées

**Méthode :** lecture des prototypes chargés dans **Factorio 2.1.23** pour les quatre matières et les quatre tailles destructibles, soit **16 couples matière/taille**. Contrôle des produits immédiats et de la santé ; deux applications directes de dégâts sur des entités neuves par couple, soit **32 applications**, pour vérifier les résistances physiques et laser. Lecture des propriétés de récupération des quatre types de fragments flottants. Instance et sauvegarde de test isolées, lancement avec `--disable-audio`.

Ces contrôles ne sont ni des mesures de rendement de collecteur ni des essais de tourelle complète. Les relances ne sont pas comptées comme des échantillons supplémentaires.

| Transformation immédiate | Machine de la future recette | Produit |
| --- | --- | --- |
| Un énorme astéroïde → destruction | Arme compatible | Trois gros astéroïdes |
| Un gros astéroïde → destruction | Arme compatible | Trois astéroïdes moyens |
| Un astéroïde moyen → destruction | Arme compatible | Trois petits astéroïdes |
| Un petit astéroïde → destruction | Arme compatible | Deux fragments flottants |
| Un fragment flottant → récupération | Collecteur | Un objet fragment |

Ces rendements sont présents pour les quatre matières officielles. La santé du prométhium est doublée par rapport aux autres matières ; cela change le cout de destruction, pas le nombre de descendants.

Les sorties viennent de `dying_trigger_effect`, avec leurs probabilités, répétitions et positions multiples. Les objets récupérés viennent de `LuaAsteroidChunkPrototype.mineable_properties`. Les noms des sorties ne doivent pas être construits par remplacement de texte. [Prototypes d’entités](https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html), [fragments flottants](https://lua-api.factorio.com/latest/classes/LuaAsteroidChunkPrototype.html).

### Exemple de calcul pour la défense

**Calcul illustratif, avec hypothèses explicites :** tourelle mitrailleuse et chargeur ordinaires, aucun bonus de recherche, astéroïdes à pleine santé, tirs atteignant leur cible, sans perte de temps de rotation ou de changement de cible. Les paramètres chargés donnent cinq dégâts physiques par balle, dix balles par chargeur et six ticks de délai entre tirs.

| Cible classique | Santé | Dégâts effectifs d’une balle | Balles nécessaires | Chargeurs consommés en moyenne |
| --- | ---: | ---: | ---: | ---: |
| Petit astéroïde | 100 | 5 | 20 | 2 |
| Astéroïde moyen | 400 | 4,5 | 89 | 8,9 |

Un moyen et ses trois petits descendants demandent donc **149 balles, soit 14,9 chargeurs en moyenne**, pour produire six fragments flottants. Les fractions de chargeur représentent une consommation moyenne avec conservation des balles restantes. Le nombre de balles de chaque destruction est arrondi séparément avant de dérouler les descendants.

La division « santé / dégâts bruts » serait fausse : la résistance physique d’un moyen réduit ici chaque balle à 4,5 dégâts. Les gros et énormes astéroïdes ont une forte réduction physique absolue ; le choix d’une autre arme devient déterminant. Les dégâts directs testés ne prouvent pas le rendement d’un système d’armes en mouvement.

Le calcul de recette doit prendre en compte les dégâts par impact, les résistances, les bonus de munitions et de tourelle, la qualité des munitions, la cadence et la consommation par chargeur. Les tirs de zone, les projectiles traversants et les dégâts répétés demandent des validations propres. [Paramètres d’attaque](https://lua-api.factorio.com/latest/concepts/AttackParameters.html), [résistances](https://lua-api.factorio.com/latest/concepts/Resistance.html), [bonus de force](https://lua-api.factorio.com/latest/classes/LuaForce.html).

## Recettes et machines proposées

### Défense

Une recette par transformation immédiate et matière, avec l’astéroïde parent comme ingrédient et les descendants comme produits. La tourelle choisie apparait dans la colonne Machine. Ses munitions, avec leur qualité, apparaissent dans les ingrédients ; une arme électrique ajoute son besoin d’électricité.

La configuration de la machine choisit l’arme et ses munitions compatibles. Les coefficients sont recalculés lorsque ce choix, leur qualité ou les recherches changent. Le nombre de tourelles vient de leur cadence utile et du nombre de tirs nécessaires à la recette. La qualité des munitions ne donne pas de qualité aux astéroïdes ou aux fragments récupérés.

Commencer par les attaques directes de la tourelle mitrailleuse, puis ajouter les autres armes après confrontation à des essais natifs. Une attaque non interprétée doit être signalée comme non prise en charge, avec ses paramètres manquants.

### Collecte

Une recette « fragment flottant → objet fragment » est exécutée par un vrai collecteur. Le collecteur, sa qualité et son nombre apparaissent comme les autres machines du tableau ; ses besoins électriques et son objet de construction peuvent être associés à cette ligne.

Le point restant à établir est sa cadence : les prototypes exposent portée, vitesses, capacité et nombre de dispositifs de préhension, mais pas un cycle de récupération fixe. Il faut caractériser un modèle de cycle dans des essais natifs : plusieurs qualités, distances de capture, densités de fragments et dispositions avec ou sans obstacles. Le réglage éventuel doit concerner les conditions de travail ou le taux d’utilisation de la machine.

La valeur saisie « fragments/s par collecteur » de la 2.2.31 ne constitue donc pas le modèle mécanique final. Elle pourra servir à conserver une calibration existante lors d’une transition, en restant explicitement identifiée comme telle. [Prototype du collecteur](https://lua-api.factorio.com/latest/prototypes/AsteroidCollectorPrototype.html).

## Orbite et trajet : un contexte commun

Le choix de l’environnement doit quitter le sélecteur de recettes de fragments. Les recettes de destruction et de collecte sont les mêmes sur plusieurs parcours ; c’est la disponibilité des différentes matières et tailles, ainsi que les conditions de déplacement, qui changent.

**Décision validée le 25 octobre 2026 : par fabrique.** Chaque fabrique possède un contexte unique, partagé par sa défense, sa collecte et sa propulsion. Un même district peut ainsi comparer plusieurs parcours.

Le contexte devra être enregistré avec la fabrique et conservé lors de sa copie et de son export/import. Il s’ajoutera aux paramètres existants, sans créer une recette de collecte par destination :

```text
Fabrique : Plateforme de science
Environnement : [Orbite ▾] [Nauvis ▾]
            ou [Trajet ▾] [Nauvis → Vulcanus ▾]

Recette                              Machine            Produits             Ingrédients
Récupération de fragments oxydés      N collecteurs      Fragments objets    Fragments flottants, électricité
Destruction de petits astéroïdes      N tourelles        Fragments flottants Petits astéroïdes, munitions
Destruction d’astéroïdes moyens       N tourelles        Petits astéroïdes   Moyens astéroïdes, munitions
Production de poussée                N propulseurs      Poussée             Combustible, comburant
```

Les « N » indiquent l’emplacement des quantités calculées ; ce schéma ne présente aucune estimation de capacité comme une mesure.

## Place de la poussée et disponibilité des astéroïdes

La poussée correspond au déplacement de la plateforme entière. Son besoin doit être calculé une seule fois pour le parcours et relié à la chaine de fabrication des fluides. L’ajouter indépendamment à chaque fragmentation ferait payer plusieurs fois le même déplacement, notamment lorsqu’un moyen passe ensuite par l’étape des petits.

Le parcours peut donc générer une demande commune de propulsion, comme une autre consommation de la fabrique, ou être représenté par une opération de déplacement ayant la poussée pour ingrédient. Ce besoin nécessite masse, vitesse ou objectif de durée, stocks et loi d’accélération. Il ne peut pas être déduit uniquement du nombre d’astéroïdes détruits.

Deux calculs doivent rester lisibles :

- Le **besoin de production** détermine quels astéroïdes convertir pour fournir les ressources demandées.
- Le **besoin défensif du parcours** inclut les astéroïdes dangereux à détruire même si leurs fragments ne sont pas nécessaires à la production.

Les proportions seules ne donnent pas le nombre d’astéroïdes rencontrés par seconde. Le flux absolu exige aussi le profil du parcours, la vitesse et la géométrie exposée de la plateforme. Des astéroïdes moyens peuvent être rencontrés directement ; ils ne doivent pas tous être fabriqués depuis un énorme astéroïde. Les fragments flottants peuvent également être disponibles directement.

Le solveur doit pouvoir choisir entre ces apports réellement présents et leurs transformations. Un parcours exigeant plus de ressources qu’il n’en fournit doit afficher un déficit ou un besoin de stock initial. Augmenter le nombre de collecteurs ne crée pas d’astéroïdes supplémentaires.

## Compatibilité et ordre de travail

1. Corriger l’icône de groupe et des recettes « Collecte — Trajets » vers le propulseur : appliqué dans les sources, avec contrôle natif du catalogue.
2. Introduire les intermédiaires typés et les recettes immédiates de fragmentation/récupération ; vérifier leurs rendements contre les prototypes et leur propagation dans les solveurs.
3. Ajouter les machines militaires, leurs munitions et les coefficients de destruction ; vérifier les attaques effectivement prises en charge dans le jeu.
4. Caractériser la cadence des collecteurs et rétablir leur quantité dans la colonne Machine.
5. Ajouter le contexte commun orbite/trajet, puis relier disponibilités, besoin défensif et propulsion.
6. Proposer une conversion vérifiable des anciennes lignes de collecte globales, avec conservation des objectifs, qualités, sous-produits, commentaires et réglages. Les anciennes recettes doivent rester reconnaissables lors du chargement des plans ; aucun remplacement silencieux par une autre orbite ou un autre trajet.

La nouvelle chaine doit être vérifiée avec des recettes désactivées, des sous-étages, des imports anciens, des munitions différentes, des recherches modifiées, l’absence de Space Age et des profils d’apparition incomplets. La validation d’un nombre de machines doit annoncer les hypothèses mécaniques qui restent nécessaires.

## État livré dans cette étape

La correction du groupe et des icônes de recettes de trajets est vérifiée par le contrôle natif du catalogue et une exécution graphique isolée du cas d’import spatial. Le sélecteur affiche bien le propulseur pour ces trajets.

[Capture du sélecteur corrigé](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/docs/images/asteroid-chain/route-picker.jpg).

La refonte des recettes, des machines et du contexte par fabrique est décrite dans le compte rendu 2.2.32. La défense exhaustive du parcours, les autres types d’armes et la demande automatique de poussée restent à compléter. L’archive 2.2.31 déjà produite conserve son contenu ; elle n’est pas remplacée par une archive portant le même numéro.
