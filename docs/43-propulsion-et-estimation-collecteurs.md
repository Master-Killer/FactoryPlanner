# Poussée et estimation des collecteurs — 2.2.31

La poussée peut être choisie comme produit de fabrique. Quatre recettes de propulsion correspondent à des remplissages de 10, 25, 50 et 80 % des deux circuits de fluides. Le propulseur reste une machine constructible, avec sa qualité ; le calcul remonte aux besoins en combustible et en comburant.

Sur une ligne de collecte, le bouton « Collecteurs ? » ouvre la saisie du débit effectif d’un collecteur. Après saisie, le tableau et la vue compacte affichent le nombre estimé. Ce débit tient compte de la qualité, du placement, des filtres et de la disponibilité des fragments. Aucun rendement n’est présélectionné.

## Utilisation

1. Dans une fabrique de plateforme spatiale, ajouter le produit **Poussée**, reconnaissable au symbole jaune natif du jeu.
2. Saisir la force souhaitée en **MN**, puis ajouter une recette de propulsion avec le remplissage voulu. Ce remplissage représente le circuit le moins rempli, pas un pourcentage de poussée.
3. Choisir la qualité du propulseur dans le réglage habituel des machines. Les deux consommations et le nombre de propulseurs sont recalculés.
4. Sur la recette de collecte d’une orbite ou d’un trajet, cliquer sur **Collecteurs ?**, puis saisir un débit total de fragments/s par collecteur. Le champ accepte une expression positive ; le laisser vide retire l’estimation.

En mode **Quantité totale**, le produit représente une **impulsion en MN·s**. Il s’agit d’une quantité de propulsion intégrée dans le temps ; les consommations sont alors des quantités de fluides. Ce mode ne détermine pas la durée d’un voyage.

L’icône du produit réutilise directement le sprite de Space Age `tooltip-category-thrust`, conformément à la demande. La machine et les recettes gardent l’icône du propulseur.

![Poussée dans la chaine de fabrication](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/docs/images/propulsion/thrust.jpg)

[Réglage des collecteurs](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/docs/images/propulsion/collector-settings.jpg) · [Vue compacte](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/docs/images/propulsion/compact.jpg) · [Quantités totales](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/docs/images/propulsion/impulse.jpg)

## Calcul et hypothèses

La génération lit les fluides filtrés, leurs valeurs énergétiques, les limites de température et les points de performance des prototypes chargés. Elle interpole séparément consommation et rendement pour chaque régime. Les propulseurs sans paire de fluides filtrés à valeur énergétique positive ne sont pas proposés : leur modélisation demanderait une sélection explicite des fluides.

Les trois solveurs utilisent ensuite des coefficients fixes pour chaque régime. La qualité du propulseur multiplie sa capacité de fonctionnement. Aucun module, diffuseur ou bonus de productivité n’est appliqué à la propulsion. Les unités de poussée restent indépendantes du sélecteur seconde/minute/heure.

Le nombre de collecteurs est `plafond(débit net de collecte / débit effectif saisi)`, avec la tolérance numérique habituelle du mod aux frontières entières. La recette de collecte existante détermine le débit net requis et les proportions des fragments ; les retours du concassage restent pris en compte dans la chaine. Le réglage est conservé dans les copies et les exports/imports.

Cette estimation suppose une capture proportionnelle à la composition de la source et des collecteurs comparables. Des collecteurs qui se partagent le même flux limité ne multiplient pas les ressources accessibles. Le nombre estimé reste distinct des besoins de construction garantis ; l’électricité des collecteurs et la défense restent à évaluer.

L’estimation des trajets constitue l’étape suivante : masse, accélération, alimentation réelle des propulseurs, stocks initiaux et capture des ressources au fil du parcours. Les recettes de propulsion présentes supposent une alimentation continue au régime choisi.

## Vérifications

**Méthode et périmètre :** exécutions natives dans des profils isolés de **Factorio 2.1.23**, avec la sauvegarde de test du dépôt et des copies des sources. Un couple test/configuration est compté une fois dans le bilan de suite ; les relances de diagnostic ne sont pas additionnées. Ces nombres ne mesurent pas les performances du mod.

- Suite complète : **91 couples test/configuration conformes sur 15 configurations**. Elle comprend notamment les configurations sans Space Age et les autres fonctions du fork. L’ajustement final de l’icône a ensuite été contrôlé dans le ZIP final par les tests spatiaux ci-dessous.
- ZIP final **2.2.31** : chargement natif séparé avec `locale=fr` et `locale=en`, **10 contrôles spatiaux conformes par langue**, incluant coefficients de propulsion, trois solveurs, qualité, listes de construction, estimations de collecte et exports/imports.
- Interface : exécution graphique native du ZIP final en français ; contrôle visuel du tableau, du réglage des collecteurs, de la vue compacte, du produit Poussée avec l’icône native et du mode Quantité totale. La Factoripédia confirme l’ordre de grandeur des unités de poussée utilisées.
- Saisie : vérification des valeurs invalides, de l’annulation, des unités lors de l’ajout et de l’édition d’un objectif, et de la conservation d’un objectif de poussée lors d’un affichage par minute.
- Traductions : contrôle exhaustif de **779 entrées françaises dans 6 fichiers** pour les clés dupliquées, les paramètres et les balises. Syntaxe Lua conforme et quatre tests du constructeur de paquets conformes.

Les coefficients officiels vérifiés correspondent notamment à environ 6 à 120 unités/s de chacun des deux fluides en qualité normale. Le réglage de débit des collecteurs est une hypothèse explicite ; aucun débit réel de collecteur ni trajet complet n’a été mesuré dans cette livraison. La conservation après export/import a été contrôlée ; un cycle complet de sauvegarde/rechargement de partie avec ces nouveaux réglages reste à vérifier.

Commandes reproductibles, avec `FACTORIO` pointant sur l’exécutable installé :

```sh
bash tests/run.sh suites
python3 -B tests/validation/french_locales.py
python3 -B -m unittest discover -s tests/validation -p 'test_package.py'
python3 -B tests/validation/package.py
python3 -B tests/validation/propulsion-package.py .git/quality-validation/artifacts/factoryplanner_2.2.31.zip --graphics
```

Le dernier contrôle charge le ZIP exact en français et en anglais, puis crée un profil graphique français supplémentaire. Tous les lancements utilisent `--disable-audio`. Les journaux et captures restent dans un répertoire temporaire isolé annoncé par le script.

## Paquet de développement

Version : **2.2.31**. Contenu du ZIP comparé aux fichiers du mod, version et absence de doublons vérifiées. Les sources et les captures sont présentes dans le dépôt ; le paquet n’a pas été installé dans la partie habituelle.

SHA-256 : `6d5289eda760afaea5f5c84d8efe038b655ba4ba9142bd1257c69b34889aa69a`.
