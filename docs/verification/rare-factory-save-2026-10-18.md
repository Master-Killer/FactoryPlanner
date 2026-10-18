# Résolution du plan rare dans la sauvegarde réelle — 18 octobre 2026

Méthode : neuf recalculs par version, répartis sur trois processus Factorio indépendants, avec trois recalculs par processus. Le chargement et sa migration précèdent les mesures. Chaque recalcul efface les caches Simplex ; LuaProfiler mesure uniquement `solver.update`. Les mêmes mods locaux et leurs réglages sont utilisés dans les deux variantes. Les recherches, qualités débloquées et bonus de la sauvegarde restent inchangés. Les journaux contiennent une observation par numéro d’échantillon et par processus, sans compter les recalculs de migration.

## Résultat

| Version | Recalculs réussis | Médiane | Minimum–maximum |
| --- | ---: | ---: | ---: |
| 2.2.24, sources `e49bccc8` | 0 / 9 | 5 455,968 ms | 5 186,929–5 552,971 ms |
| 2.2.25, décomposition reconstruite après les pivots dégénérés | 9 / 9 | 201,456 ms | 177,389–208,764 ms |

La variante corrigée vérifie chaque étage, des nombres de machines finis et non négatifs, ainsi que les quatre objectifs : recherche à 120 unités/s, coffres en acier rares à 100/h, wagons de marchandises rares à 100/h et fours en acier rares à 100/h.

Ces durées concernent ce plan et cette machine. Elles mesurent le calcul, pas le rendu graphique ni la latence des clics. La fluidité de l’interface après redémarrage reste à confirmer dans la partie du joueur.

## Cause et correction

La sauvegarde reproduit l’échec que le réimport de l’export dans une partie de test ne reproduisait pas. Le calcul fautif est celui de l’étage principal, identifiant 11858 : 53 contraintes et 91 variables avant ajout des variables artificielles. Les sous-étages se résolvent.

Sur le tableau extrait, des pivots dégénérés échangent des variables sans faire progresser la solution. Les mises à jour successives de la décomposition LU accumulent des erreurs numériques, puis les choix de variables se répètent jusqu’au plafond. Une reconstruction complète de la décomposition après ces pivots rétablit la convergence. L’augmentation du plafond en 2.2.24 prolongeait donc l’échec et rendait les recalculs perceptiblement plus longs.

La modification de production reste limitée à cette reconstruction dans `SimplexTableau.lua`. Le nouveau test conserve les coefficients et l’ordre des colonnes issus de la sauvegarde ; il contrôle les objectifs et tous les bilans matière, indépendamment du statut renvoyé par le solveur. Le test de pondération tolère désormais un résidu inférieur à 10⁻¹² sur une recette inutilisée, au lieu d’exiger un zéro flottant exact. Les tests des très petits flux restent actifs.

## Validation et livraison

- Suite native complète : 74 cas réussis, dans sept suites et quatorze configurations.
- Traductions : 724 entrées françaises contrôlées, avec présence des clés, paramètres, balises et unicité.
- Archive 2.2.25 chargée en français avec les mods locaux et la sauvegarde fournie : trois recalculs supplémentaires réussis, avec les mêmes assertions sur les étages et les objectifs. Ces recalculs supplémentaires ne font pas partie du tableau de mesures ci-dessus.
- SHA-256 de l’archive : `f25ea4e37af51732dab3a141152616aa6e4ca5b4d5ff8fd11a8b4f01851beeda`.
- SHA-256 de la sauvegarde fournie, identique avant et après les essais : `cc9def814e5137a754ee20e2f67d88fe1388ff405ff5db339633d4d9123e7252`.
- Sauvegarde source conservée ; les essais utilisent des répertoires de données temporaires.

Les journaux des neuf observations par variante et les rapports détaillés sont conservés dans `.git/quality-validation/rare-factory-save-2026-10-18/`. Le journal de validation de l’archive française est dans `.git/quality-validation/artifacts/factoryplanner_2.2.25-save-fr.log`.

## Reproduire

Le script ciblé `tests/validation/rare-factory-save.py` recharge la sauvegarde fournie avec les mods installés, sans modifier les recherches ni les bonus. Il prend le chemin de sauvegarde, `--mods` et `--output`, et accepte `--reference e49bccc8` pour la comparaison. La variable `FACTORIO` désigne l’exécutable local.

Le test du tableau extrait s’exécute avec `bash tests/run.sh suite space-age normal SavedTableau`. Il ne dépend pas du fichier de sauvegarde personnel.

Quitter complètement Factorio puis le relancer est nécessaire pour que la partie ouverte utilise la nouvelle archive.
