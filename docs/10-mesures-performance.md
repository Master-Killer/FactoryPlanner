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

## Après réduction des sorties libres

Une seconde série reprend exactement les trois tailles, les trois processus par mode, les trois échauffements et les cinq observations par processus. Les journaux sont indépendants de la première série. Chaque export retiré du tableau n’a ni consommateur, ni objectif, ni poids d’export ; son débit complet est reconstruit à partir des nombres de machines résolus. Les objectifs, intermédiaires, plans ordinaires et tableaux internes de sous-étages conservent leurs contraintes.

| Mesure | Lignes | Officielle 2.1.18, ms | Branche ordinaire, ms | Branche qualité, ms |
| --- | --- | --- | --- | --- |
| Génération cumulée | catalogue | 55.666 | 99.492 | 110.896 |
| Résolution | 10 | 1.289 | 1.279 | 2.434 |
| Résolution | 50 | 39.314 | 40.203 | 46.565 |
| Résolution | 100 | 227.840 | 227.768 | 240.536 |
| Construction GUI | 10 | 4.216 | 4.347 | 7.723 |
| Construction GUI | 50 | 18.019 | 18.399 | 35.222 |
| Construction GUI | 100 | 36.504 | 37.778 | 73.034 |

La résolution qualité passe de **15 798,898 ms à 240,536 ms** pour la chaine de cent recettes. Les quinze observations de chaque série étayent cette comparaison locale ; elle ne prédit pas le gain pour un autre graphe. La génération est un repère exploratoire sur trois chargements seulement et varie sensiblement entre les séries : aucune conclusion causale de gain ou régression du catalogue n’est tirée de ces valeurs. Aucune durée GPU ou latence d’action utilisateur n’est annoncée.

La conservation des qualités de surplus est vérifiée explicitement dans le cas de grande demande légendaire. Les cas de minage, de coproduits, de recyclage, de sous-étages et de persistance ont aussi passé après la réduction.
