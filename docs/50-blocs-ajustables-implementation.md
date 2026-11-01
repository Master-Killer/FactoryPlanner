# Simplex et blocs à plusieurs sorties — 2.2.37

## Utilisation

Pour un nouveau plan, choisir simplement **Simplex**. Les recettes restent dans leurs blocs et sont calculées ensemble, sans option de calcul supplémentaire.

À l’ouverture d’un ancien plan Simplex, une barre propose **Convertir le plan** ou **Conserver le calcul existant**. L’ouverture seule ne change pas ses résultats. Le choix de conserver le calcul est enregistré ; le bouton de conversion reste disponible. Séquentiel et gaussien restent accessibles dans le choix habituel du solveur.

Pour le bloc contenant circuits verts, circuits rouges et plaques de cuivre :

| Portée du manipulateur | Réglage |
| --- | --- |
| Plan entier | Circuits verts, rouges et cuivre : **Contraint**, dans les qualités souhaitées. |
| Bloc courant, à l’intérieur du bloc circuits | Ces mêmes objets : **Sortie uniquement**. |
| Blocs consommateurs | Autoriser les entrées correspondantes ; leurs recettes les autorisent déjà par défaut. |

Ne pas ajouter les circuits verts aux produits finaux si leur seul usage est interne. Le bloc fabrique ce que demandent les fioles et les autres consommateurs. Un objectif final explicite reste possible, même si les excédents de cet objet sont interdits au niveau du plan.

**Contraint** dans un bloc ferme sa frontière dans les deux sens. Un objectif final ne permet pas de traverser cette frontière fermée.

Ctrl + clic sur la recette représentative d’un bloc replié active ou désactive ce bloc. Sur une recette à l’intérieur, la même commande ne modifie que cette recette. Les états individuels sont conservés quand un bloc est suspendu. Le calcul classique conserve son rôle particulier pour la première recette.

## Calcul et compatibilité

Chaque recette possède son nombre de machines propre. Les échanges autorisés relient le bilan de chaque bloc à celui de son parent. Les objets peuvent traverser plusieurs frontières, qui doivent toutes autoriser leur passage.

Les bilans des blocs sont reconstruits à partir des productions et consommations effectivement calculées. Les échanges opposés sont compensés ; les transferts internes ne deviennent pas des achats extérieurs et ne reçoivent pas de pénalité arbitraire. Les frontières libres partagent une équation de conservation, ce qui évite de grossir inutilement le tableau numérique. Les frontières fermées ou à sens unique restent distinctes. Le bilan global et les contraintes locales sont vérifiés après restitution.

Les poids configurables restent enregistrés mais sont inactifs dans le calcul commun. Les anciens plans restent proportionnels jusqu’à leur conversion explicite. Leurs choix de compatibilité sont sauvegardés, copiés et exportés avec le plan. Les nouveaux plans n’ont pas de sélecteur de mode ; choisir Simplex suffit. Les blocs à une seule recette conservent leur frontière lors de la navigation.

Les plans spatiaux conservent automatiquement le calcul déjà validé ; leur conversion n’est pas proposée. Les choix de fournisseur, itinéraires et capacités des convoyeurs ne sont pas modélisés. Plusieurs répartitions entre fournisseurs autorisés peuvent être équivalentes.

## Vérifications numériques et sauvegardes

Méthode de comptage : un cas enregistré dans une configuration du banc Factorio compte une fois, indépendamment du nombre d’assertions et des relances ciblées. La suite complète exécutée pendant l’intégration comporte **98 cas dans 15 configurations**, tous conformes ; les scénarios qui vérifient les anciens poids et les sous-blocs proportionnels déclarent explicitement leur état de compatibilité. Les contrôles ciblés ajoutés ensuite et ceux du ZIP final sont décrits séparément ; ils ne sont pas additionnés à ce total comme de nouveaux cas.

| Suite | Cas conformes | Configurations |
| --- | ---: | ---: |
| Dimensions | 1 | 1 |
| Générateur | 9 | 3 |
| Bibliothèque | 24 | 1 |
| Qualité | 26 | 2 |
| Solveurs | 5 | 1 |
| Spatial | 15 | 1 |
| Vues | 18 | 6 |

Le scénario synthétique vérifie notamment :

- 3 rouges/s, consommant chacun 2 verts, plus 5 verts/s pour les fioles : fabrication de **11 verts/s**, dont **5 sortent du bloc**.
- Demande des fioles portée à 8/s : fabrication de **14 verts/s**, avec la même sortie rouge.
- Demande indépendante de cuivre ; objectifs finaux contraints définis par débit ou nombre de machines.
- Recette représentative désactivée ou indisponible ; bloc suspendu et réactivé ; frontière fermée dans un bloc imbriqué.
- Fournisseurs équivalents, échanges croisés et cycle avec ou sans source réelle de matière ; aucune production à partir d’un cycle fermé déficitaire.
- Copie des contraintes et états, conservation d’une politique pour une qualité absente, navigation d’un bloc à une recette, absence d’effet d’un bloc vide sur le calcul.
- Frontières de vapeur à 500 °C ; demande à 165 °C non satisfaite par cette vapeur ; frontière de fluide fermée.
- Commandes réelles de l’interface, contraintes et sélections indépendantes entre portées, absence du sélecteur technique, Simplex commun par défaut, conversion explicite et décision de compatibilité conservée.

Les valeurs précédentes sont des résultats attendus de recettes synthétiques déterministes, pas des mesures déduites des captures de l’utilisateur. Un autre scénario utilise les recettes natives de circuits, cuivre et fioles, en qualité inhabituelle : il vérifie les demandes indépendantes, la séparation des qualités, les quantités totales, l’export/import et les poids inactifs.

Le **ZIP final 2.2.37** est chargé dans des processus Factorio distincts en français et en anglais. Dans chaque langue, les deux scénarios numériques passent, puis quatre exécutions graphiques vérifient séparément le bloc, le plan entier, la proposition de conversion et les recettes qualifiées. Le contrôle des traductions françaises et les tests d’immuabilité des archives passent également.

Les sauvegardes du ZIP final sont vérifiées dans quatre processus successifs : référence officielle 2.1.19, migration vers le nouveau mod, réouverture sans changement, puis retrait d’une qualité de test. Les contraintes locales, choix des anciens moteurs, poids enregistrés, première recette désactivée et descendant suspendu survivent à la réouverture. Les anciens plans restent en attente de conversion et une décision de conserver l’ancien calcul survit également au changement de processus. Les sauvegardes personnelles ne sont pas utilisées.

Preuves locales :

- Rendus et journaux du paquet révisé : `/private/tmp/fp-blocks-package-ffnrmnyq/`.
- Journal des suites complètes : `.git/quality-validation/simplex-default-2.2.37-suites.log`.
- Sauvegardes et journaux : `.git/quality-validation/fp-quality-persistence-qw0xp0ef/` et sauvegardes de l’instance de validation.
- Profileurs internes : `.git/quality-validation/fp-blocks-performance-gkmg4hs9/` ; [rapport conservé dans le dépôt](verification/blocs-performances-2026-11-01.md).

Toutes les instances de validation démarrent avec `--disable-audio` et des données utilisateur isolées. Ces scénarios ne reproduisent pas l’ensemble exact de mods et le plan de la capture utilisateur, dont aucun export n’a été fourni.

## Rendu natif inspecté

Les captures ci-dessous proviennent du ZIP final chargé dans Factorio. Les images conservées dans le dépôt sont réduites pour la lecture ; les captures originales restent dans les preuves locales.

![Conversion explicite d’un ancien plan](images/quality/ui-2.2.37-conversion.png)

![Portée du bloc et sortie interne](images/quality/ui-2.2.37-bloc.png)

![Portée globale et bilan externe nul](images/quality/ui-2.2.37-plan.png)

![Recettes natives inhabituelles et poids inactifs](images/quality/ui-2.2.37-qualite.png)

## Mesures et limites

Méthode : neuf configurations synthétiques combinant trois tailles de chaine et trois profondeurs, comparées aux mêmes chaines à plat ; deux passages de préparation puis cinq mesures retenues par configuration et mode. Les durées sont issues des profileurs internes, sans délai des outils d’automatisation. Le temps total inclut préparation, calcul numérique et restitution ; les dimensions sont relevées à l’entrée du solveur. Le rapport détaillé précise les répétitions à plat.

Ce corpus vérifie la croissance du problème sur des chaines simples. Il ne mesure pas les performances d’un grand ensemble de mods avec recyclage ou de la sauvegarde personnelle. Aucune accélération générale ni répartition unique entre fournisseurs n’est garantie.

## Paquet local

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.37.zip`.

SHA-256 : `78b6ba8c7f4fea62bdb27bda7ad682525607783eead9257042ef6ffe833b87b4`.

La version 2.2.37 a été révisée à la demande explicite de l’utilisateur avant son installation en jeu. Les ZIP précédents sont conservés dans `.git/quality-validation/revisions/2.2.37/`.

Le lien versionné est installé dans `/Users/francoisdevemy/Applications/Factorio 2.1/user-data/mods/`. Les anciennes archives sont conservées. Quitter complètement Factorio puis le relancer pour charger cette version ; le mod reste activé dans la liste locale. Aucun envoi distant n’est effectué.
