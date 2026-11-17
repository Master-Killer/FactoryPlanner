# Sous-usines et surplus de qualité : reproduction et proposition

**Rectification du 17 novembre, après tes annotations :** la persistance de contrainte après suppression est confirmée. Le faux statut « non bornée » est démontré dans des scénarios contrôlés, mais mes premiers tests débloquaient aussi l’épique et le légendaire et ne reproduisaient donc pas les recherches de ta partie. Les exports inchangés se résolvent lorsque seules les qualités jusqu’à rare sont accessibles. [Nouveaux essais et comparaison YAFC](complement-yafc-et-retests.md).

La proposition conserve une règle commune : **une frontière de sous-usine doit contrôler les échanges autorisés ; un surplus autorisé doit rester un résultat du calcul, sans imposer sa consommation.**

Ce dossier contient une investigation et un prototype de diagnostic isolé. Aucun fichier du mod ni aucune installation personnelle n’a été modifié.

## Méthode et limites

Tests natifs dans Factorio **2.1.24**, avec les mods officiels Space Age, Quality et Recycler, en français et avec `--disable-audio`. Chaque cas est réimporté depuis l’export fourni, dans des données utilisateur et un répertoire de mods temporaires. Toutes les technologies sont débloquées de manière identique. Les bonus de la sauvegarde personnelle ne sont pas encodés dans ces exports : les débits intermédiaires peuvent donc différer de cette sauvegarde.

Les tableaux présentent **trois imports indépendants par variante** ; les étapes d’un même import ne sont pas comptées comme des répétitions. Les captures graphiques utilisent un import supplémentaire. Aucun résultat de performance n’est revendiqué. Le contrôle mathématique parcourt toutes les équations du modèle capturé.

Archive principale : `factoryplanner_2.2.39.zip`, SHA-256 `2c054a2deea347e1ef3f1ae3702250fc7595312184e7258fb9857d54354166be`. Les fichiers Lua du dépôt au commit `892014b2` sont identiques à ceux de cette archive. Comparaison native supplémentaire avec les archives 2.2.37 et 2.2.38 conservées dans `.git/quality-validation/artifacts/`.

## 1. Convoyeurs et bras robotisés dans les fioles vertes

Export : [plan.txt](plan.txt).

La sous-usine logistique contient initialement la recette des fioles, sans recette de convoyeur ni de bras. Elle conserve toutefois une contrainte locale **Engrenage → Contraint**. Le nouvel essai confirme ton souvenir : contraindre les engrenages puis supprimer leur recette et toute consommation locale laisse cette règle en mémoire ; elle bloque un convoyeur ajouté ensuite (trois imports sur trois). Cette contrainte interdit à la fois l’entrée et la sortie d’engrenages.

| Action par les gestionnaires réels de l’interface | Résultat, trois imports sur trois |
| --- | --- |
| Import sans modification | Objectif 135,36 atteint |
| Clic droit sur le flux convoyeur ou bras | Objectif atteint ; consultation sans modification |
| Clic gauche sur ce même flux | Aucune solution : le clic applique `Contraint` et interdit l’import nécessaire |
| Ajout de la recette convoyeur ou bras depuis un ingrédient | Aucune solution : la nouvelle recette consomme des engrenages, dont l’import est déjà interdit |
| Après ajout, passer **Engrenage → Entrée uniquement** | Objectif 135,36 rétabli |
| Après ajout, fabriquer les engrenages dans cette sous-usine | Objectif rétabli en conservant l’interdiction d’échange |

Ce sont deux mécanismes différents : sélectionner un flux peut involontairement changer sa règle ; ajouter une recette peut rendre active une ancienne restriction jusque-là sans effet. Le message générique ne permet pas de les comprendre.

![Ajout du convoyeur : engrenages contraints](images/echec-convoyeur.png)

![Bras robotisé : entrée d’engrenages autorisée](images/bras-entree-autorisee.png)

### L’export local fonctionne déjà dans le calcul commun

Un autre essai interdit l’import global d’engrenages, autorise leur entrée dans le bloc logistique et les fournit depuis la sous-usine des moteurs. Fermer ensuite la sortie d’engrenages du fournisseur fait échouer le calcul ; remettre **Sortie uniquement** le rétablit. Ces actions utilisent le manipulateur de flux existant, sans changer le mode de l’usine. Répété trois fois avec les convoyeurs, puis trois fois avec les bras.

Le besoin « un bloc produit plusieurs objets et alimente les autres » est donc mathématiquement réalisable avec les frontières actuelles. Il faut supprimer le choix global imposé et rendre la manipulation locale explicite.

Preuves : [résultats des variantes](preuves/resultats.md), [journal natif](preuves/reproduction.log), captures et journaux graphiques dans ce dossier.

## 2. Minerais de qualité et faux statut « non bornée »

Exports successifs : [premier export qualité](plan-qualite.txt), [dernier export qualité](plan-qualite-2.txt).

| Variante en 2.2.39 | Premier export qualité | Dernier export qualité |
| --- | --- | --- |
| Import tel quel | Résolu 3/3 | **Non bornée 3/3** |
| Retrait des modules de qualité des foreuses | Résolu 3/3 | Non bornée 3/3 |
| Ajout de fonderies inhabituel + rare | Non bornée 3/3 | Non bornée 3/3 |
| Ajout de fonderies pour les quatre qualités supérieures | Résolu 3/3 | Résolu 3/3 |
| Minerais supérieurs explicitement en sortie uniquement | Résolu 3/3 | Non bornée 3/3 |
| Projection des seuls surplus terminaux gratuits, dans le diagnostic | Résolu 3/3 | **Résolu 3/3** |
| Ancien calcul par sous-usine, témoin seulement | Résolu 3/3 | Résolu 3/3 |

Le premier export qualité ne reproduit donc pas immédiatement la capture dans cet environnement ; une variation des recettes suffit néanmoins à faire apparaitre le défaut. Le dernier export le reproduit directement et de façon répétée. Retirer les modules ne suffit plus lorsque les recettes de qualité sont déjà présentes.

![Dernier export : solution non bornée](images/qualite-non-bornee.png)

Le dernier export donne aussi **Non bornée 3/3 en 2.2.37 et 3/3 en 2.2.38**. La fusion récente de FP officiel n’a donc pas introduit ce cas. Ces plans ne contiennent aucun objectif d’ingrédient : le mécanisme de récompense des ingrédients limités n’explique pas directement cette reproduction.

### Une preuve indépendante du statut retourné

Le diagnostic capture la matrice avant son calcul. Une transformation exacte retire uniquement les lignes dont les contributions sont des productions positives et une sortie externe gratuite : aucune consommation, aucun transfert de bloc ni objectif n’est supprimé. Les sorties sont reconstruites à partir des quantités de recettes calculées. Dans ce scénario **avec toutes les technologies débloquées**, ces lignes correspondent aux minerais épique et légendaire et aux plaques de fer rares inutilisées. Cela ne décrit pas ta partie, où les deux dernières qualités sont verrouillées ; cette preuve ne suffit donc pas à expliquer ta capture.

![Même export : calcul rétabli et minerais épique/légendaire en surplus](images/qualite-retablie.png)

Le calcul simplifié résout ensuite le plan. Le vérificateur indépendant réinjecte ses recettes et échanges dans **la matrice originale non simplifiée** :

- 80 égalités et 125 variables vérifiées, avec quantités positives ou nulles ;
- erreur relative de conservation maximale de `4,53 × 10⁻¹⁵`, sous le seuil de contrôle `10⁻⁸` ;
- objectif borné : sa seule variable récompensée possède une limite explicite de 135,36.

Le modèle du scénario toutes technologies débloquées est donc admissible et son objectif est borné. **Le statut `unbounded` est erroné.** Une consommation supplémentaire des minerais ne devrait pas être nécessaire.

Le code contient déjà une élimination des surplus terminaux gratuits (`unconstrained_products` dans `simplex_engine.lua`), mais la désactive pour le calcul commun (`not factory_data.adjustable_blocks`). Le prototype vérifie qu’une projection conservatrice rétablit ces deux exports. Il ne prouve pas encore quelle opération interne du Simplex produit le faux statut : les variables artificielles de cout `1e100` sont une piste numérique à instrumenter, pas une cause démontrée.

Preuves : [premier export](preuves/qualite-1.md), [dernier export](preuves/qualite-2.md), [2.2.37](preuves/qualite-2-v37.md), [2.2.38](preuves/qualite-2-v38.md), [contrôle de la matrice](preuves/controle-modele.md). Les matrices conservées sont des fixtures techniques utilisées par le vérificateur, pas le rapport d’analyse.

## 3. Correction proposée

### Interface : décisions locales et réversibles

Conserver le manipulateur de flux dans chaque sous-usine. Un clic sélectionne l’objet ; seul un changement explicite de règle modifie le calcul. Afficher l’échange calculé avec le reste de l’usine et préciser que le réglage appartient à la sous-usine courante.

Deux présentations possibles :

1. **Modification minimale recommandée** : garder les cinq choix actuels, mais renommer `Contraint` en **Aucun échange** et `Libre` en **Entrée et sortie** ; les choix **Entrée uniquement**, **Sortie uniquement** et **Règles par défaut** restent disponibles. Ajouter une aide qui explique les deux directions. Ces états couvrent déjà les quatre combinaisons d’autorisations, sans nouveau format de données.
2. Deux sélecteurs séparés **Entrée / Sortie** : plus explicites, mais plus encombrants. Permettre en plus une règle par défaut indépendante par direction demanderait d’étendre les données ; ce n’est pas nécessaire pour résoudre le besoin actuel.

Exemple pour le bloc circuits : autoriser la sortie des circuits rouges, des circuits verts et éventuellement des plaques de cuivre ; garder les fils de cuivre en **Aucun échange** si leur fabrication doit rester interne. Les fioles vertes peuvent alors recevoir les circuits verts du bloc circuits. Aucun choix définitif à la création de l’usine.

Supprimer une règle devenue orpheline après suppression : aucune recette locale, aucun objectif et aucune recette désactivée ne référence plus cet objet. Conserver les règles encore pertinentes. Ne pas effacer automatiquement une restriction existante lors de l’ajout d’une recette. Dans le cas reproduit, indiquer plutôt : **« Engrenages nécessaires dans ce bloc ; entrée interdite et aucune recette locale ne les produit »**, avec accès au réglage et à l’ajout de recette. Cette explication doit être limitée aux contradictions effectivement établies, sans prétendre expliquer tous les échecs du Simplex.

### Solveur : frontières locales et surplus sans consommateur

- Retirer la sélection utilisateur globale « sous-blocs ajustables / ancien calcul » et le dialogue de conversion. Utiliser les règles locales d’entrée/sortie comme décisions utilisateur. La compatibilité des données existantes doit rester interne ; conserver les restrictions déjà enregistrées.
- Garder le calcul commun pour les plans Simplex qui échangent des productions entre blocs. Un mélange de solveurs d’étages ne résout pas à lui seul la dépendance entre leurs sorties ajustables.
- Généraliser prudemment la projection déjà présente : retirer seulement les surplus terminaux gratuits et autorisés, puis reconstruire leurs quantités à partir des recettes. Ne jamais contourner une interdiction locale, un objectif, une limite d’ingrédient ou un consommateur de cette qualité.
- Conserver la validation globale et locale après reconstruction. Vérifier aussi le diagnostic `unbounded` avec une véritable direction d’amélioration admissible ; si cette vérification échoue, recalculer ou signaler un échec numérique, sans transformer arbitrairement le statut en succès.

Cette simplification corrige les scénarios toutes technologies testés, mais reste insuffisante : un nouveau témoin plafonné à rare échoue même après projection. Elle ne constitue donc pas à elle seule une correction complète. Voir le complément pour la recommandation actualisée. La conservation des anciens résultats à ratios fixes demande une vérification distincte : retirer le dialogue ne justifie pas de promettre leur équivalence automatique avec un calcul commun.

### Vérifications à ajouter lors de l’implémentation

Les exports de ce dossier deviennent les régressions principales : ajout convoyeur/bras avec restriction explicite ; activation/désactivation d’une sortie fournisseur ; surplus de chaque qualité sans consommateur ; consommation partielle puis complète ; interdiction locale de sortie ; objectif d’ingrédient ; réouverture d’une ancienne usine sans dialogue ni perte de réglages. Vérifier visuellement la sélection sans mutation et les libellés FR/EN.

## Relancer

Depuis la racine du dépôt :

```sh
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py --quality second
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/verifier_modele.py docs/reproductions/flux-sous-usines-2026-11-17/preuves/modele-original
```

`--archive CHEMIN` compare une archive locale. `--quality first` utilise le premier export qualité. `--graphics baseline` produit une capture native ; avec `--quality second --graphics project-surplus`, le diagnostic montre le calcul rétabli. Chaque exécution annonce son répertoire temporaire, avec journal, modèles capturés et rapport. Le lanceur utilise `tests/test.zip`, le mod de test isolé et l’archive indiquée ; il ne modifie pas le ZIP ni les fichiers du jeu personnel.
