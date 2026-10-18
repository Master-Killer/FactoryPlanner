# Quantités totales et fabrication des composants — 2.2.26

L’usine existante permet maintenant de choisir **Quantité totale**, à côté de `/s`, `/min` et `/h`. Un objectif de 100 objets représente alors une quantité à fabriquer. Les produits, sous-produits et ingrédients du tableau utilisent cette même unité, sans créer un autre écran.

Le changement de mode conserve les nombres affichés : 100 objets/min deviennent 100 objets au total ; choisir ensuite `/min` redonne 100 objets/min. Les objectifs définis par tapis ou par machines sont convertis en quantités. Le choix est enregistré dans chaque usine et conservé lors de sa duplication et de son export.

Les machines restent accessibles pour configurer leurs effets et leurs modules. Leurs nombres, les diffuseurs et les valeurs de puissance sont masqués. Les usines en quantité totale sont exclues des bilans de débit du district. Les copies vers un combinateur reprennent les quantités totales.

Dans **Utilitaires → Composants**, **Créer une chaine de fabrication** crée une nouvelle usine en quantité totale, identifiée par le suffixe `Σ`. L’action reprend les machines et modules affichés, avec leurs qualités, le périmètre usine/niveau et le traitement des lignes terminées. Elle utilise les besoins complets affichés, sans déduire l’inventaire ni les fabrications manuelles en attente. Les hypothèses de productivité et de qualités futures de l’usine source sont reprises.

Les recettes de fabrication sans ambigüité sont ajoutées automatiquement, puis leurs ingrédients sont développés de la même manière. Les sources virtuelles de ressources restent des besoins externes. Les choix entre plusieurs recettes restent à effectuer par clic sur les ingrédients. Un ingrédient déjà examiné ne relance pas le développement d’un cycle.

Les résultats restent théoriques : le calcul conserve les rendements du solveur existant. Les quantités peuvent être fractionnaires et les sorties de qualité sont des moyennes ; ce mode ne simule pas des opérations entières ni des barres de productivité initialement vides.

## Vérifications

Méthode : exécution de toutes les suites natives avec Factorio **2.1.22**, dans une instance isolée. Les deux nouveaux scénarios vérifient les changements de mode, les besoins de matériaux, la duplication, les bilans du district, les combinateurs et la conversion des composants avec plusieurs qualités et périmètres. Toutes les suites passent, y compris les scénarios de collecte d’astéroïdes ajoutés séparément au dépôt.

- `tests/suites/views/quantity-total.lua` : 100 engrenages demandent 200 plaques sans productivité ; les combinateurs reprennent 100 et 200, même si la préférence de période est la minute. Les objectifs issus de tapis ou de machines sont convertis et la chaine automatique atteint le minerai.
- `tests/suites/quality/quantity-total.lua` : qualités distinctes des machines et modules, sous-niveaux, lignes terminées et conservation des hypothèses de qualités futures.
- Contrôle visuel réel, en français, du tableau en quantité totale et du bouton de conversion dans les utilitaires. Les tests montent les traductions du sous-module comme l’archive livrée.
- Syntaxe Lua, syntaxe du lanceur de tests et contrôle exhaustif des entrées françaises : conformes.

L’archive `factoryplanner_2.2.26.zip` est produite par `tests/validation/package.py`. L’intégrité ZIP et la correspondance de toutes les sources et traductions incluses sont vérifiées. La même archive passe une création de carte et un chargement natif en `locale=fr` puis en `locale=en`, sans sauvegarde personnelle.

SHA-256 : `47c1e687471e97873972f98898c43712068cef0068ec691fd2c5b46c3df28998`.

Journaux de chargement : `/private/tmp/fp-quantity-2.2.26-w39guy4_/{fr,en}/{create,runtime}.log`.
