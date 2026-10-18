# Collecte d’astéroïdes par orbite et par trajet

La collecte est disponible comme pseudo-recette multi-produits depuis le sélecteur habituel des fragments. Choisir une orbite ou un trajet complet fournit une composition théorique commune ; les recettes de concassage consomment ensuite les fragments, avec leurs modules, leurs qualités et leurs retours habituels.

Le débit affiché est une quantité totale de fragments à collecter. La source ne contribue ni aux totaux de machines, ni à la liste de construction, ni aux actions de placement. L’interface indique que son électricité et sa défense ne sont pas estimées.

## Calcul et limites

Les données viennent des prototypes finaux chargés. Les produits récupérables sont lus dans les propriétés de minage des fragments ; les effets de destruction sont parcourus jusqu’aux fragments finaux, en tenant compte des répétitions, des positions multiples et des probabilités. Les noms des objets ne sont pas déduits de ceux des astéroïdes.

Pour un trajet, le calcul intègre les probabilités brutes par segments et ajoute l’influence des deux orbites avant de normaliser les produits. Il représente le trajet complet avec une progression uniforme, sans attente aux extrémités. Les trajets partiels et les cycles avec arrêts demandent une autre modélisation.

Les compositions supposent une destruction complète et une récupération proportionnelle. Les filtres, les pertes, la disposition des collecteurs, la géométrie de la plateforme et sa vitesse peuvent modifier la collecte réelle. Aucun nombre de collecteurs n’est prédit. Les profils avec des vitesses d’astéroïdes différentes, des cycles de fragmentation ou des effets non interprétables sont écartés et signalés dans le sélecteur. Les modifications apportées uniquement par des scripts en partie ne peuvent pas être déduites des prototypes.

## Vérifications

Méthode : exécution native dans Factorio 2.1.22, copies isolées des sources et de la sauvegarde de test. La suite complète de la version isolée a validé 78 couples test/configuration sur 14 configurations. Une seconde copie incluant les changements préexistants de quantités totales a validé 80 couples sur les mêmes 14 configurations. Ces nombres comptent chaque test une fois par configuration et ne sont pas des mesures de performance.

Les nouveaux contrôles couvrent le catalogue officiel complet, la fragmentation des différentes tailles, les probabilités de produits, les profils invalides, l’absence de Space Age, les trois solveurs sur un cas simple, le bilan analytique 3 : 2 : 1, les excédents, les lignes désactivées et l’import/export. L’usine de science spatiale fournie a été importée dans un district de plateforme et complétée par la collecte, en conservant les machines et modules rares. Un changement d’orbite vers un trajet recalcule le bilan ; un prototype disparu invalide la ligne au lieu de choisir une autre source.

Deux processus de serveur liés uniquement à 127.0.0.1 ont vérifié une véritable sauvegarde puis son rechargement : une usine avec l’orbite de Nauvis et une avec le trajet Nauvis–Vulcanus. Les identités des sources, les débits enregistrés, les qualités des machines et les résultats recalculés sont conservés. Les archives de sauvegarde ont été contrôlées.

Le sélecteur, le tableau principal et la vue compacte ont été inspectés sur des captures du rendu natif. L’affichage compact du débit a été raccourci après constat d’un débordement. Les contrôles de traduction vérifient les paramètres, les balises et l’unicité des clés ; le paquet final doit aussi être chargé avec les langues française et anglaise.

Scripts reproductibles, avec `FACTORIO` pointant vers l’exécutable local :

- `bash tests/run.sh suites`
- `python3 -B tests/validation/asteroid-spawning.py`
- `python3 -B tests/validation/asteroid-persistence.py`
- `python3 -B tests/validation/french_locales.py`

## Vérification native de l’interpolation

Méthode : cinq plateformes identiques maintenues à 10, 30, 50, 70 et 90 % d’une connexion synthétique. Après 2 000 ticks d’amorçage, comptage pendant 22 000 ticks avec suppression des fragments à chaque tick pour ne compter chaque apparition qu’une fois. Paramètre de fréquence artificiellement réglé à 300 ; vitesses des fragments identiques. Ce contrôle ne mesure pas la capacité de collecte d’une plateforme.

Les deux orbites produisent exclusivement du métal et de l’oxyde, avec des influences de 0,6 et 0,4. La connexion produit exclusivement du carbone, avec un maximum à 40 % du trajet. Comparaison à l’addition des trois contributions interpolées linéairement. Tolérance par proportion : cinq écarts types binomiaux plus 0,5 point de pourcentage ; au moins 1 000 apparitions par position.

| Position | Apparitions | Métal observé / attendu | Carbone observé / attendu | Oxyde observé / attendu |
| --- | ---: | ---: | ---: | ---: |
| 10 % | 1720 | 75.99 % / 76.92 % | 24.01 % / 23.08 % | 0.00 % / 0.00 % |
| 30 % | 1994 | 39.02 % / 40.00 % | 60.98 % / 60.00 % | 0.00 % / 0.00 % |
| 50 % | 1624 | 16.63 % / 16.67 % | 83.37 % / 83.33 % | 0.00 % / 0.00 % |
| 70 % | 1184 | 0.00 % / 0.00 % | 67.48 % / 66.67 % | 32.52 % / 33.33 % |
| 90 % | 1454 | 0.00 % / 0.00 % | 18.71 % / 18.18 % | 81.29 % / 81.82 % |

Total : **7976 apparitions distinctes**. Les comparaisons sont conformes.

Limites : les apparitions modifiées par script, les vitesses variables, les effets conditionnels, la géométrie des plateformes réelles et les rendements des collecteurs ne sont pas validés par ce contrôle.
