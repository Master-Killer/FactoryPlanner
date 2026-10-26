# Plateforme, arrivées et collecte — 2.2.35

La provenance se choisit dans les recettes des fragments flottants ou des astéroïdes. Le choix ajoute une source réelle, les destructions intermédiaires nécessaires et une recette de plateforme. Chaque tourelle garde sa recette de munitions modifiable. Les fragments collectés respectent les proportions de cette chaine ; les excédents restent visibles.

## Contraintes disponibles

Dans la machine de la recette **Plateforme spatiale**, régler largeur, longueur et masse, puis choisir ce que le calcul doit déterminer : vitesse, largeur, longueur ou débit atteignable à caractéristiques fixées. Le champ calculé est affiché en lecture seule.

- **Débit demandé → propulsion :** garder la géométrie et la masse fixes, calculer la vitesse, puis ajouter une recette de propulsion depuis l’ingrédient Poussée.
- **Trois propulseurs imposés → débit :** ajouter un objectif Poussée défini par **3 machines**, avec la recette de remplissage choisie. Le calcul déduit la vitesse des trois propulseurs et plafonne le débit atteignable. La poussée consommée par le déplacement peut laisser un produit net nul.
- **Trois propulseurs et débit demandé → largeur :** conserver les trois machines imposées et choisir **Calculer : Largeur**. La longueur et la masse restent fixes.

Les dimensions et la masse sont des contraintes de conception ; elles ne sont pas déduites d’une plateforme existante ni des composants du plan. Un trajet représente une croisière uniforme sur sa longueur entière. Les phases d’accélération, les attentes et les stocks du voyage ne sont pas simulés. Une incapacité à atteindre l’objectif reste signalée avec le débit effectivement calculé.

## Formules

### Apparitions

Avec `W` et `H` en cases, les dimensions de génération sont `w = W + 96` et `h = H + 120` dans Factorio 2.1.23. Ces marges sont lues dans `prototypes.utility_constants.asteroid_spawning_offset`.

Pour une vitesse `V` en km/s, poser `S = w + h` et `D = S + w × V / 6`. Le débit d’un type vaut :

| Situation | Débit par seconde |
|---|---|
| Orbite | `60 × fréquence_carte / 1024 × p × S` |
| Trajet | `60 × fréquence_carte / 1024 × (p_trajet × A + p_orbites × B)` |

Sur un trajet : `A = 0,1 × S` si `V < 12`, sinon `D`. Pour les influences des orbites, `B = 0,1 × S` à l’arrêt, sinon `D` lorsque la plateforme suit son parcours. Les probabilités sont absolues, issues des prototypes chargés ; elles ne sont pas remplacées par des pourcentages normalisés. Les profils de trajet intègrent les points d’apparition et l’influence des deux extrémités sur le parcours complet, à vitesse constante.

Source primaire : [formule publiée par Rseding91](https://gist.github.com/Rseding91/aecc426adc32039844f6d43bf3f3c63f). Les définitions chargées proviennent de `LuaSpaceLocationPrototype.asteroid_spawn_definitions` et `LuaSpaceConnectionPrototype.asteroid_spawn_definitions`.

### Vitesse et poussée

Le calcul évalue l’expression **chargée par le jeu**, `space_platform_acceleration_expression`, avec la masse en kg et la vitesse interne `u = V / 60`. Il recherche l’équilibre d’accélération nulle dans les deux sens. L’expression de l’installation 2.1.23 est :

```text
[T / (1 + M / 10 000 000)
 - (90 × u² × (M / 200)^0,80 + 10 000) × signe(u)] / M / 60
```

La conversion entre la poussée interne `T` et le produit Poussée existant est `P = 0,06 × T` en MN. Les recettes de propulseurs utilisent leurs performances chargées, le remplissage choisi, les valeurs énergétiques des deux fluides et la qualité. L’expression native reçoit aussi largeur et hauteur pour les installations qui les utilisent.

### Collecteurs : estimation de couverture

Le flux réel d’arrivée limite maintenant le dimensionnement. Avec `F` fragments collectés/s, `λ` fragments flottants disponibles/s après les destructions choisies et `R` le rayon du collecteur :

```text
fraction de couverture c = min(1, 2R / B)
cycle effectif = max(cycle mécanique, 1 / (λ × c))
nombre de collecteurs = F × cycle effectif
```

`B = 2(w + h)` en orbite ou sur trajet lent ; `B = w` sur trajet rapide. C’est une approximation de répartition uniforme sur le périmètre ou la largeur exposée. Elle ne simule pas un placement réel ni les trajectoires de chaque fragment.

Le cycle mécanique estime `2 × max(distance_moyenne − rayon_dépôt, 1) / vitesse_des_dispositifs / nombre_de_dispositifs`. La distance moyenne utilise une grille de 24 × 24 points candidats dans la zone avant du collecteur. Rayon, dispositifs et vitesse tiennent compte de la qualité. Rotation, concurrence entre collecteurs et captures groupées restent hors modèle. Le nombre obtenu est une estimation, pas une garantie de capture.

## Vérifications

Méthode : exécution de toutes les suites natives du dépôt, soit **96 couples cas/configuration dans 15 configurations**, sans double compte des résumés. Les 15 cas Space Age comprennent la chaine de science fournie, le surplus, l’import/export, les trois propulseurs imposés, la masse, la largeur résolue et l’ouverture du sous-étage qui provoquait le plantage.

Contrôle indépendant des apparitions : **15 plateformes isolées**, trois géométries et cinq états (orbite, trajet à l’arrêt, 6, 12 et 120 km/s). Mesure pendant 22 000 ticks après 2 000 ticks d’amorçage, position à 50 %, fréquence de carte 25. Chaque fragment est compté puis supprimé à son apparition. **64 501 apparitions distinctes** ; les nombres absolus restent dans la tolérance de cinq écarts types de Poisson plus une apparition. Ce contrôle porte sur les apparitions, pas sur les captures.

La validation FR/EN du paquet final et les captures natives sont consignées avec l’archive installée. Les résultats historiques 2.2.34 ne valident pas ce nouveau modèle.

Paquet final : **2.2.35**, chargé avec 15 contrôles en français, 15 en anglais et un parcours graphique français examiné. Migration native depuis 2.2.34 vérifiée sur deux plans de science spatiale. Contrôle de 852 entrées françaises et quatre tests du contrat de paquet conformes.

SHA-256 de l’archive installée : `e5fef502415a7b2262feff2c21eed0af7f734bfc3d3e546e09709a77b0a72441`.

Les captures et journaux sont conservés dans le dossier local `chaine-asteroides/2.2.35` des artefacts de cette conversation. L’installation utilise le lien versionné `factoryplanner_2.2.35.zip` ; les versions précédentes sont conservées. Un redémarrage complet du jeu reste nécessaire.
