# Sélecteur de produits et recherche de qualité — 2.2.12

La qualité des produits se choisit désormais dans une barre sous la grille d’items, au-dessus des boutons Annuler et Confirmer. Les qualités ont des boutons directs ; la palette native reste accessible. Cette barre reste disponible quand la recherche ne trouve aucun item et elle est aussi utilisée lors de la modification d’un objectif existant.

Les items de la grille affichent le badge de la qualité sélectionnée. Les fluides et les grandeurs spéciales n’acquièrent pas de qualité ; la barre est désactivée lorsqu’un tel produit est sélectionné.

## Recherche

La recherche combine les termes de nom et de qualité, sans distinction de casse. Elle accepte les traductions disponibles et les noms internes. Une qualité nommée explicitement sélectionne cette qualité dans la barre :

| Recherche | Résultat |
| --- | --- |
| `wagon rare` | Items dont le nom contient « wagon », qualité rare sélectionnée |
| `wagon peu commun` | Même principe avec le nom traduit d’une qualité en plusieurs mots |
| `cargo-wagon epic` | Noms internes de l’item et de la qualité |
| `rare` | Items de la grille à la qualité rare |

Le choix manuel d’une autre qualité ne réécrit pas le texte saisi. Si cette qualité contredit celle indiquée dans la recherche, aucun résultat ne correspond : retirer le terme de qualité ou modifier la recherche. Deux qualités différentes dans la même recherche ne définissent pas un ensemble de qualités ; les objectifs restent exacts.

## Rendu vérifié

Ces captures natives de Factorio 2.1.21 ont été ouvertes et vérifiées après ajustement de la taille des icônes. Le scénario utilise des traductions de test pour les noms français. Les objectifs en arrière-plan sont des données de test sans lignes de production, ce qui explique le diagnostic visible derrière la fenêtre.

![Barre de qualité sous la grille](images/quality/ui-2.2.12-product-quality-footer.png)

![Recherche « wagon rare » et badges correspondants](images/quality/ui-2.2.12-product-quality-search.png)

## Vérifications et travail parallèle

**Méthode de comptage :** tous les cas enregistrés des six suites ont été exécutés dans leurs configurations, chaque couple cas/configuration étant compté une fois. Ce comptage ne mesure ni les assertions ni la couverture. L’ensemble passe : **64 exécutions de cas dans 13 configurations**, dont 20 dans les deux configurations de qualité. Le journal complet est `.git/quality-validation/fp-picker-validation-6bhqsbeh/run.log`.

Le nouveau cas contrôle la position de la barre, la recherche traduite en plusieurs mots, les noms internes, les badges, les protections contre les objectifs en double, l’exclusion des fluides des recherches de qualité et la conservation de la qualité lors de la confirmation. Le test graphique ciblé passe également ; ses captures sont conservées dans `.git/quality-validation/fp-picker-validation-u40_zuzr/images`.

Le travail est limité à `picker_dialog.lua`, un fichier de libellés anglais séparé et les tests de qualité. Les validations utilisent des copies temporaires et un répertoire Factorio distinct de celui de l’autre agent. Aucune sauvegarde personnelle n’est ouverte.

Les changements parallèles de menus, raccourcis et infobulles sont conservés dans les commits `ff7ffee4` et `3d461327` de la version 2.2.11. Notre commit `79d1655b` vient ensuite. Les suites complètes ont passé sur leur état combiné. La version 2.2.12 contient les deux travaux ; le paquet 2.2.11 reste conservé.

## Livraison

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.12.zip`.

SHA-256 : `77f2665250dc34adf494928b62934e2572e7668794a2fa72c2191d57e0319c3f`.

Un nouveau lien `factoryplanner_2.2.12.zip` dans le dossier personnel de mods Factorio 2.1 permet de charger la version. Quitter complètement Factorio puis relancer. Les règles du solveur et le format des sauvegardes restent inchangés.
