# Observations comparées sur les chaines conservées

Méthode : neuf exports distincts et trois variantes de diagnostic ; deux profils de recherche ; trois imports neufs par variante de calcul et profil. Le tableau ci-dessous résume 144 observations, sans additionner les essais préparatoires. Deux exports invalides sont exclus de la comparaison des débits. Le lanceur conserve les données du fork et applique seulement les changements de calcul décrits dans le [rapport](../../41-verification-chaines-officielle-2.1.21.md).

Chaque série de trois imports produit exactement la même observation, hors numéro de répétition. Les écarts sont comparés avec les tolérances relative 10⁻⁶ et absolue 10⁻⁸. Les seuils servent à comparer des nombres flottants, pas à masquer une différence d’approvisionnement.

| Plan ou diagnostic | Profil | Lieu | Actuel | Règles amont adaptées | Écarts de débit au-delà des tolérances |
| --- | --- | --- | --- | --- | ---: |
| ancien-carburant-qualifie | all | nauvis | solved | solved | 0 |
| ancien-charbon | all | nauvis | invalid | invalid | Exclu |
| ancien-fabrique-rare | all | nauvis | solved | solved | 0 |
| ancien-recherche-90 | all | nauvis | invalid | invalid | Exclu |
| ancien-recyclage-electromagnetique | all | fulgora | solved | solved | 7 |
| ancien-vulcain | all | vulcanus | solved | solved | 0 |
| nouveau-electromagnetique-gaussien | all | fulgora | solved | solved | 0 |
| nouveau-raffinage-rare | all | nauvis | solved | solved | 0 |
| reproduction-43 | all | nauvis | solved | solved | 0 |
| nouveau-electromagnetique-gaussien-simplex | all | fulgora | solved | solved | 0 |
| ancien-recyclage-electromagnetique-closed | all | fulgora | solved | solved | 7 |
| ancien-recyclage-electromagnetique-local_accumulator | all | fulgora | solved | solved | 0 |
| ancien-carburant-qualifie | rare | nauvis | solved | solved | 0 |
| ancien-charbon | rare | nauvis | invalid | invalid | Exclu |
| ancien-fabrique-rare | rare | nauvis | solved | solved | 0 |
| ancien-recherche-90 | rare | nauvis | invalid | invalid | Exclu |
| ancien-recyclage-electromagnetique | rare | fulgora | solved | solved | 7 |
| ancien-vulcain | rare | vulcanus | solved | solved | 0 |
| nouveau-electromagnetique-gaussien | rare | fulgora | solved | solved | 0 |
| nouveau-raffinage-rare | rare | nauvis | solved | solved | 0 |
| reproduction-43 | rare | nauvis | solved | solved | 0 |
| nouveau-electromagnetique-gaussien-simplex | rare | fulgora | solved | solved | 0 |
| ancien-recyclage-electromagnetique-closed | rare | fulgora | solved | solved | 7 |
| ancien-recyclage-electromagnetique-local_accumulator | rare | fulgora | solved | solved | 0 |

## Écarts détaillés

Les mêmes différences apparaissent dans les deux profils. Les tableaux suivants utilisent le profil `all`. Les unités des flux sont par seconde ; `machines` désigne un nombre de machines et `crafts` des fabrications par seconde.

### ancien-recyclage-electromagnetique

| Donnée | Objet ou ligne | Actuel | Règles amont adaptées |
| --- | --- | ---: | ---: |
| inputs / amount | entity/custom-electric-power | 4362585333.76 | 4361701174.82 |
| inputs / amount | item/accumulator | 0 | 0.159137012632 |
| inputs / amount | item/battery | 0.530456708773 | 0 |
| lines / machines | root/22 iron-plate-recycling normal | 67.0706461135 | 67.1016669737 |
| lines / crafts | root/22 iron-plate-recycling normal | 611.684292555 | 611.9672028 |
| lines / machines | root/7 accumulator normal | 44.0264863342 | 43.8989727023 |
| lines / crafts | root/7 accumulator normal | 36.63003663 | 36.5239452883 |

### ancien-recyclage-electromagnetique-closed

| Donnée | Objet ou ligne | Actuel | Règles amont adaptées |
| --- | --- | ---: | ---: |
| inputs / amount | entity/custom-electric-power | 4466026814.89 | 4465142655.95 |
| inputs / amount | item/accumulator | 0 | 0.159137012632 |
| inputs / amount | item/battery | 0.530456708773 | 0 |
| lines / machines | root/22 iron-plate-recycling normal | 85.9913182149 | 86.0223390751 |
| lines / crafts | root/22 iron-plate-recycling normal | 784.24082212 | 784.523732365 |
| lines / machines | root/7 accumulator normal | 44.0264863342 | 43.8989727023 |
| lines / crafts | root/7 accumulator normal | 36.63003663 | 36.5239452883 |

## Besoins extérieurs complets, sept exports valides

Profil `all`. Une valeur absente du résultat est présentée comme zéro. Les sorties ciblées et tous les débits de lignes sont également comparés par la sonde.

### ancien-carburant-qualifie

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| fluid/water|15 | 98.5584193711 | 98.5584193711 |
| item/automation-science-pack | 8.14332247557 | 8.14332247557 |
| item/chemical-science-pack | 8.14332247557 | 8.14332247557 |
| item/iron-plate | 18.0481437845 | 18.0481437845 |
| item/logistic-science-pack | 8.14332247557 | 8.14332247557 |
| item/piercing-rounds-magazine | 3.6096287569 | 3.6096287569 |
| item/solid-fuel | 1.86336679195 | 1.86336679195 |
| item/stone-wall | 7.2192575138 | 7.2192575138 |

### ancien-fabrique-rare

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| entity/custom-electric-power | 2023267366.8 | 2023267366.8 |
| fluid/crude-oil|25 | 5790.6481114 | 5790.6481114 |
| fluid/water|15 | 742.784305165 | 742.784305165 |
| item@4:rare/plastic-bar | 1.19533192415 | 1.19533192415 |

### ancien-recyclage-electromagnetique

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| entity/custom-electric-power | 4362585333.76 | 4361701174.82 |
| fluid/heavy-oil|25 | 920.616637318 | 920.616637318 |
| fluid/light-oil|25 | 82.9384357944 | 82.9384357944 |
| fluid/water|15 | 1330.05823169 | 1330.05823169 |
| item/accumulator | 0 | 0.159137012632 |
| item/battery | 0.530456708773 | 0 |
| item/scrap | 4836.57538797 | 4836.57538797 |

### ancien-vulcain

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |

### nouveau-electromagnetique-gaussien

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| entity/custom-electric-power | 4641121315.62 | 4641121315.62 |
| fluid/heavy-oil|25 | 920.616637318 | 920.616637318 |
| fluid/light-oil|25 | 82.9384357944 | 82.9384357944 |
| fluid/sulfuric-acid|25 | 8.90028034853 | 8.90028034853 |
| fluid/water|15 | 266.011646338 | 266.011646338 |

### nouveau-raffinage-rare

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| entity/custom-electric-power | 2116272158.07 | 2116272158.07 |
| fluid/crude-oil|25 | 6053.05833968 | 6053.05833968 |
| fluid/water|15 | 774.260036482 | 774.260036482 |

### reproduction-43

| Flux extérieur | Actuel, /s | Règles amont adaptées, /s |
| --- | ---: | ---: |
| entity/custom-electric-power | 4239405.76923 | 4239405.76923 |
| fluid/heavy-oil|25 | 1.6 | 1.6 |
| fluid/water|15 | 1.2 | 1.2 |
| item/cargo-wagon | 1.2 | 1.2 |

Les journaux natifs complets, dont la télémétrie servant à ces comparaisons, sont conservés dans `journaux/`. Aucun chronométrage d’appel d’outil n’intervient dans ces résultats.
