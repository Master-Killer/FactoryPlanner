# Mesures dans Factorio

Première série : calcul de production au commit `48bad50f`, Factorio 2.1.21 mac-arm64. Ces mesures précèdent la réduction des sorties libres du tableau qualité.

Méthode : trois processus indépendants par mode ; trois échauffements puis cinq observations par taille et processus. Les médianes de résolution et de construction GUI regroupent 15 observations par case. La génération cumule tous ses appels pendant chaque chargement, puis prend la médiane de trois chargements par mode. Les bases Simplex sont effacées avant chaque résolution. Le temps vient de LuaProfiler ; aucune durée d’appel d’outil n’est utilisée.

La référence officielle et la branche ordinaire utilisent les mêmes problèmes et le même jeu de mods. Le mode qualité utilise des modules sur chaque étape : il représente un autre problème et ne permet pas de calculer un gain par rapport à l’officielle. Les plans sont des chaines synthétiques acycliques de 10, 50 et 100 recettes.

| Mesure | Lignes | Officielle 2.1.18, ms | Branche ordinaire, ms | Branche qualité, ms |
| --- | --- | --- | --- | --- |
| generation | catalogue | 54.781 | 58.358 | 87.853 |
| solve | 10 | 1.161 | 1.252 | 35.064 |
| solve | 50 | 39.672 | 39.465 | 2172.356 |
| solve | 100 | 225.181 | 227.089 | 15798.898 |
| ui | 10 | 4.061 | 4.310 | 7.673 |
| ui | 50 | 17.265 | 17.987 | 50.856 |
| ui | 100 | 36.331 | 37.228 | 75.619 |

La mesure GUI couvre la création et l’actualisation des éléments des vues principale et compacte, pas le coût GPU ni la latence interactive. Ces chaines ne représentent pas les très grands plans Pyanodon ni les cycles complexes. Les valeurs sont locales à cette machine ; aucun gain général n’est annoncé.
