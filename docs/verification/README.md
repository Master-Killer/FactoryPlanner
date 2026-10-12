# Reproduction ciblée de la branche publique

Le diagnostic utilise la fonction originale de `vapopescu/FactoryPlanner` au commit **`7b6fd8214c804e65df3d4e443f5b382754728c14`**, avec deux prototypes synthétiques et quatre effets déterministes. Il ne teste ni le moteur Factorio ni la totalité de la branche.

Depuis la racine de cette copie dédiée, dont les références ont été téléchargées :

```sh
git show 7b6fd8214c804e65df3d4e443f5b382754728c14:modfiles/backend/calculation/solver_util.lua > /private/tmp/fp-quality-branch-solver-util.lua
luac -p docs/verification/probe-public-branch.lua
lua docs/verification/probe-public-branch.lua /private/tmp/fp-quality-branch-solver-util.lua
```

Résultats observés avec Lua 5.5.0 :

| Effet | Somme des probabilités | Valeur négative | Nombre d’entrées |
| --- | --- | --- | --- |
| 0 | 1 | Non | 1 |
| +0,1 | 1 | Non | 2 |
| −0,1 | 0 | Non | 0 |
| +2 | 1 | Oui | 2 |

Ces cas prouvent deux défauts de cette fonction sur des entrées synthétiques précises. Ils ne constituent pas un taux de défauts, une estimation de performance ou une validation en jeu. Le commit, le module original et les prototypes d’entrée doivent être conservés identiques pour reproduire le résultat.

## Deux modèles linéaires avec sw-rates

Le script `probe-sw-simplex.lua` charge le Simplex public de sw-rates au commit **`2c478700a9b4f0b0c30a20686cadb19e3a307ac5`**. Il ne recopie pas son code. Pour le reproduire, télécharger ou extraire ce fichier à la révision exacte dans un dossier temporaire, puis passer son chemin au script :

```sh
luac -p docs/verification/probe-sw-simplex.lua
lua docs/verification/probe-sw-simplex.lua /chemin/vers/la/source/sw-rates-calc-extreme/scripts/simplex.lua
```

Les deux cas sont des systèmes synthétiques dont la solution se calcule algébriquement, décrits dans le [comparatif](../03-sw-rates-et-choix-du-solveur.md). Le script vérifie les valeurs à une tolérance absolue de `1e-9`.

| Cas | Producteurs | Consommateurs | Recycleurs |
| --- | --- | --- | --- |
| Réemploi du coproduit | 20 | 1 | 0 |
| Boucle dissipative | 12,8 | 1 | 14,4 |

Exécution observée sous Lua 5.5.0, sans Factorio. Aucun temps de calcul n’est utilisé comme mesure de performance, et ces cas ne constituent pas une validation du moteur FP ni des probabilités de qualité du jeu.
