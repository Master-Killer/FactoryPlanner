# Chaine spatiale de production — 2.2.32

Ce document décrit la version 2.2.32. Le parcours et les réglages de collecte sont remplacés par [la correction 2.2.33](46-collecte-automatique-orbite-trajet.md).

## Comportement livré

La collecte n’est plus proposée comme une source de fragments entièrement transformés. Le sélecteur présente les étapes de récupération et de fragmentation :

```text
Astéroïde énorme + munitions → tourelle → gros astéroïdes
Gros astéroïde + munitions   → tourelle → astéroïdes moyens
Astéroïde moyen + munitions → tourelle → petits astéroïdes
Petit astéroïde + munitions → tourelle → fragments flottants
Fragment flottant          → collecteur → fragment en inventaire
Fragment en inventaire     → concasseur → ressources
Ressources                 → fabrication des munitions et des fluides propulsifs
Fluides propulsifs          → propulseur → poussée
```

Chaque fragmentation conserve uniquement ses descendants immédiats. Les quatre matières officielles sont décrites à partir des prototypes chargés, sans fabriquer les noms de leurs produits. Le fragment flottant et l’objet récupéré sont des flux distincts, même s’ils partagent l’illustration du jeu.

Les quantités de tourelles et de collecteurs occupent la colonne Machine. Leurs objets sont inclus dans la liste des composants à construire. Les fragments et les astéroïdes sont affichés dans les colonnes Produits et Ingrédients, avec les unités du plan et dans le mode Quantité totale. La fabrication des munitions peut se dérouler comme n’importe quelle autre recette.

[Tableau natif de la chaine](images/asteroid-chain/chain.jpg) · [Paramètres du collecteur](images/asteroid-chain/collector.jpg) · [Contexte par fabrique](images/asteroid-chain/environment.jpg).

## Réglages

### Environnement par fabrique

Le dialogue de modification de la fabrique contient le choix **Orbite / trajet**. L’option de trajet utilise l’icône du propulseur du jeu. Le contexte est enregistré, copié et exporté avec la fabrique. Il applique les conditions de surface d’une plateforme spatiale à cette fabrique, indépendamment du district où elle est rangée.

La recette **Astéroïdes rencontrés** fournit les tailles d’astéroïdes et les fragments flottants effectivement présents dans la composition de cet environnement. Elle ne les détruit pas et ne les récupère pas. La progression sur un trajet est supposée uniforme en distance, avec l’influence des orbites aux extrémités et sans attente aux destinations. Le solveur calcule le flux de rencontres nécessaire à l’objectif, pas un nombre de rencontres disponibles par seconde.

La source reste bloquée tant que le contexte n’est pas configuré ou que le lieu enregistré n’existe plus. Un environnement absent n’est pas remplacé silencieusement par un autre.

### Défense

Les munitions sont choisies à travers la variante de recette de destruction ; leur qualité se règle dans le dialogue de la machine. La consommation et le temps de tourelle sont recalculés selon :

- la santé et les résistances de la cible ;
- les dégâts de chaque impact et la capacité du chargeur ;
- les bonus de dégâts des munitions et de la tourelle ;
- la qualité des munitions et la recherche de cadence.

Les balles sont arrondies à chaque destruction ; le chargeur est consommé en moyenne, en conservant les balles restantes pour la cible suivante. La qualité des munitions ne produit pas d’astéroïdes ni de fragments de meilleure qualité.

Cette version prend en charge les attaques directes instantanées des tourelles à munitions compatibles, dont la mitrailleuse avec les trois chargeurs officiels. Les tirs de zone, les projectiles, les faisceaux, les effets traversants et les dégâts répétés ne sont pas extrapolés à partir d’un DPS. Les temps calculés supposent des tirs continus sur des cibles à pleine santé, sans rotation, changement de cible ni tir manqué.

### Collecteurs

Le dialogue standard de la machine conserve le choix du collecteur et de sa qualité, et ajoute :

- une distance moyenne de récupération, initialement de **10 cases**, à choisir dans la zone réelle de capture ;
- une utilisation utile du cycle, initialement de **100 %**, à réduire pour tenir compte des attentes et rotations.

Le cycle idéal utilise un aller-retour rectiligne, un fragment par voyage, la vitesse et le nombre de dispositifs de préhension de la qualité choisie. Le taux d’utilisation allonge ce cycle. L’électricité suppose tous les dispositifs en mouvement et une alimentation complète.

Ces valeurs sont des hypothèses de dimensionnement. Les captures groupées, les obstacles, la recherche des cibles et la concurrence entre collecteurs peuvent modifier le débit réel. Augmenter les machines ne démontre pas qu’il existe assez de fragments disponibles.

### Poussée

La poussée reste un produit explicite des recettes de propulseur existantes. Elle peut être ajoutée aux objectifs de la même fabrique et dérouler la fabrication du combustible et du comburant. Elle est affichée en MN, avec l’icône native de poussée du jeu.

Le contexte du trajet ne déduit pas encore automatiquement cette demande : il manque un modèle de masse, de vitesse et de durée du déplacement. La poussée n’est donc pas facturée arbitrairement à chaque fragmentation.

## Conversion d’une fabrique existante

Les anciennes recettes globales restent chargeables, mais sont masquées par défaut dans le sélecteur. Dans les paramètres d’une fabrique qui les utilise, cocher **Créer une copie avec la chaine complète**, puis soumettre.

La conversion conserve la fabrique initiale et ajoute une copie contenant les étapes nécessaires au profil d’apparition. Les objectifs, les machines de fabrication déjà présentes, les qualités, les modules et les commentaires restent disponibles. L’ancienne calibration de débit reste dans l’original pour comparaison ; elle ne remplace pas le modèle mécanique de la copie.

La copie utilise le contexte de la source initiale et des chargeurs ordinaires pour la destruction. Un plan qui mélange plusieurs orbites ou trajets doit être séparé avant conversion : l’option est désactivée pour éviter de choisir arbitrairement un contexte unique. Si les transformations ne sont pas prises en charge, la copie n’est pas ajoutée.

## Vérification

**Méthode :** tests exécutés dans des copies et instances Factorio 2.1.23 isolées, toujours avec `--disable-audio`. Les relances de réparation ne sont pas additionnées aux cas distincts. Les mesures natives ci-dessous utilisent les ticks du jeu, jamais la durée d’un appel d’automatisation.

- Suite complète : **92 couples cas/configuration**, sur **15 configurations**, conformes. Inclut l’absence de Space Age, les trois solveurs, les recherches, la qualité des munitions, les quantités de machines, les composants, les recettes désactivées, la copie et l’export/import.
- Cas de chaine : récupération depuis les petits et moyens astéroïdes ; fabrication des munitions et poussée dans la même fabrique ; conversion de l’export spatial initial et d’une collecte dans un sous-étage ; protection des plans à contextes multiples.
- Armes : **13 impacts réels** sur un astéroïde moyen, couvrant trois chargeurs, deux qualités de munitions, deux états de bonus, plus un contrôle de la qualité de la tourelle. Les dégâts attendus et observés concordent à la tolérance du test.
- Collecteurs : **24 observations de première capture**, trois distances (5, 8 et 10 cases), deux qualités (ordinaire et légendaire), quatre répétitions par combinaison. Une plateforme neuve est préparée pour chaque observation, avec alimentation électrique et filtre ; un petit astéroïde détruit fournit les fragments. Ces observations contrôlent le fonctionnement natif et montrent des délais variables ; elles ne mesurent ni un débit stationnaire ni un rendement universel.
- Contrôle graphique : tableau de la chaine, paramètres du collecteur et contexte de la fabrique dans une instance française isolée.

Sondes reproductibles :

```sh
python3 -B tests/validation/asteroid-native.py --factorio /chemin/vers/factorio
```

Archive exacte `factoryplanner_2.2.32.zip` : **11 contrôles en français et 11 en anglais**, puis **un contrôle graphique natif en français**, conformes. SHA-256 : `7afe0e3496c9348aae18d65d7f96e473decec215af80de0ab018e482220d9b80`. Chaque langue est chargée dans une instance isolée neuve ; la vérification visuelle porte sur le rendu français. Aucune sauvegarde personnelle ni installation de mod n’est modifiée.

## Limites restantes

Le calcul décrit la chaine nécessaire à la production demandée. Il ne dimensionne pas encore la défense contre tous les astéroïdes dangereux du trajet, y compris ceux dont les ressources seraient inutiles. Les astéroïdes non utilisés peuvent rester en surplus.

Le flux absolu des rencontres et la durée interplanétaire demandent une simulation de déplacement et une géométrie exposée de plateforme. Les armes autres que les attaques directes prises en charge demandent également leurs propres contrôles natifs. Ces limites sont explicites dans les infobulles ; elles ne sont pas remplacées par des consommations inventées.
