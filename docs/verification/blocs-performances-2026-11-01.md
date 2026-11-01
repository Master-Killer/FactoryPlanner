# Mesures du calcul commun des blocs

Méthode : neuf configurations synthétiques (10, 50 ou 100 recettes ; 1, 3 ou 6 frontières imbriquées), comparées à la même chaine à plat dans le mode proportionnel. Deux passages de préparation puis cinq mesures par configuration et mode, soit 90 observations retenues. Les trois séries à plat de chaque taille répètent le même problème ; elles ne constituent pas des topologies supplémentaires. Un processus indépendant par mode. Les durées proviennent des profileurs internes de Factorio ; aucun délai d’automatisation n’est inclus. Le temps total inclut préparation, résolution et restitution ; le temps numérique est mesuré dans SimplexTableau.solve. Ce corpus explore taille et profondeur de chaines simples, pas les performances d’un ensemble réel de mods avec recyclage.

| Mode | Recettes | Frontières | Lignes × colonnes | Médiane totale (ms) | Médiane numérique (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| blocks | 10 | 1 | 14 × 34 | 2.626 | 1.863 |
| blocks | 10 | 3 | 18 × 38 | 4.544 | 3.517 |
| blocks | 10 | 6 | 24 × 44 | 8.629 | 7.346 |
| blocks | 50 | 1 | 54 × 154 | 79.788 | 74.574 |
| blocks | 50 | 3 | 58 × 158 | 94.005 | 88.279 |
| blocks | 50 | 6 | 64 × 164 | 122.886 | 116.705 |
| blocks | 100 | 1 | 104 × 304 | 479.272 | 467.353 |
| blocks | 100 | 3 | 108 × 308 | 570.494 | 555.125 |
| blocks | 100 | 6 | 114 × 314 | 667.095 | 643.065 |
| flat | 10 | 0 | 12 × 32 | 1.852 | 1.209 |
| flat | 10 | 0 | 12 × 32 | 1.912 | 1.247 |
| flat | 10 | 0 | 12 × 32 | 2.109 | 1.266 |
| flat | 50 | 0 | 52 × 152 | 66.323 | 61.758 |
| flat | 50 | 0 | 52 × 152 | 64.740 | 60.420 |
| flat | 50 | 0 | 52 × 152 | 64.846 | 60.805 |
| flat | 100 | 0 | 102 × 302 | 446.991 | 435.827 |
| flat | 100 | 0 | 102 × 302 | 441.857 | 426.672 |
| flat | 100 | 0 | 102 × 302 | 448.717 | 437.285 |
