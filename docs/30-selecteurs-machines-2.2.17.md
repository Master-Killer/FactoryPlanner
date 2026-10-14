# Sélecteurs des machines sans amélioration de qualité — 2.2.17

Dans le dernier export utilisateur, l’objectif est un coffre normal et les fours sont des `steel-furnace`. Modifier la qualité d’une recette de cette chaine redirige ses ingrédients et ses produits vers une autre qualité. Comme ces fours n’acceptent pas d’amélioration de qualité, le choix direct encombre le tableau et facilite une modification contraire au flux attendu.

## Comportement livré

Le tableau masque le sélecteur sur les lignes de consommation et sur les lignes sans possibilité d’améliorer la qualité. Le badge de recette est conservé. Le réglage reste accessible en cliquant sur la machine, dans **Recipe input quality** ; annuler conserve la valeur initiale, confirmer applique la modification.

Une ligne conserve le sélecteur direct si elle peut recevoir un module à effet qualité positif compatible avec sa machine et sa recette, et possède un emplacement de module, ou si elle possède déjà un effet qualité positif. La propriété native `can_set_quality` reste nécessaire. Les fours en acier et en pierre sont donc masqués, alors qu’une assembleuse compatible conserve le choix.

Cela préserve la possibilité de traiter des ingrédients rares dans un four : le réglage d’entrée continue d’exister dans sa configuration et le calcul reste inchangé.

## Vérifications

**Méthode de comptage :** l’ensemble des cas enregistrés dans les six suites a été exécuté, chaque couple cas/configuration étant compté une fois. Les **67 cas dans 13 configurations passent**, dont 22 dans les deux configurations de qualité. Il ne s’agit ni d’un nombre d’assertions ni d’une mesure de couverture. Journal : `.git/quality-validation/fp-qualified-fuel-validation-uz5p7eve/run.log`.

Le nouveau test natif fait produire des plaques rares à des fours sans modules, vérifie le bilan du modèle, l’absence du sélecteur direct et la présence du réglage avancé. Les tests d’interface existants vérifient le choix sur les assembleuses et les actions Confirmer/Annuler.

L’export exact de la chaine de coffres a également été importé dans une instance graphique isolée. Le test vérifie les trois fours sans sélecteur direct, les assembleuses avec leur sélecteur, puis le réglage avancé d’un four. Les captures suivantes ont été ouvertes et vérifiées. Les notifications de conseils proviennent de la recherche débloquée dans cette instance de test.

![Tableau de la chaine utilisateur](images/quality/ui-2.2.17-furnace-selectors.png)

![Réglage avancé conservé](images/quality/ui-2.2.17-furnace-quality-settings.png)

## Carburants et travail parallèle

Le fonctionnement proportionnel des sous-étages est conservé, conformément au choix utilisateur. La [copie du plan avec les chaudières au niveau principal](examples/carburants-qualite-chaudieres-au-niveau-principal.txt) a été réimportée et recalculée avec les deux charbons qualifiés effectivement consommés. Le [diagnostic des carburants](29-fours-et-carburants-qualifies.md) précise le protocole et les limites.

La version reprend le travail commité de l’autre session en 2.2.16, notamment la vitesse de recherche et l’ouverture des technologies. Les tests utilisent des copies et des répertoires Factorio séparés. Le commit d’implémentation de l’interface est `93f50a64`.

## Livraison

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.17.zip`.

SHA-256 : `7a1cceeee50b6022b572553d2f1be70b556d2e8e998f241403258fde98475528`.

Un nouveau lien `factoryplanner_2.2.17.zip` dans le dossier personnel de mods Factorio 2.1 permet de charger la version. Quitter complètement Factorio puis relancer. L’archive 2.2.16 est conservée.
