# Reproduction des contraintes de sous-usines

Méthode : export fourni réimporté à neuf pour chaque action, trois répétitions par variante dans un processus Factorio isolé. Les actions passent par les gestionnaires réels de l’interface. Les observations sont identifiées par variante, répétition et étape ; les étapes intermédiaires ne sont pas comptées comme des répétitions supplémentaires. Une exécution graphique ne comporte qu’un import et ne mesure pas les performances.

| Action | Résultats finaux | Objectif calculé / demandé | Entrée locale d’engrenages | Sortie d’engrenages du bloc moteurs | Import global d’engrenages |
| --- | --- | ---: | ---: | ---: | ---: |
| delete-gear-unreferenced | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| delete-gear-consumed | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| baseline | solved (3/3) | 135.36 / 135.36 | 0 | 97.7199 | 0 |
| right-belt | solved (3/3) | 135.36 / 135.36 | 0 | 97.7199 | 0 |
| right-inserter | solved (3/3) | 135.36 / 135.36 | 0 | 97.7199 | 0 |
| left-belt | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| left-inserter | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| add-belt | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| add-inserter | no_solution (3/3) | 0 / 135.36 | 0 | 0 | 0 |
| add-belt-gear-input | solved (3/3) | 135.36 / 135.36 | 48.8599 | 146.58 | 0 |
| add-inserter-gear-input | solved (3/3) | 135.36 / 135.36 | 97.7199 | 195.44 | 0 |
| add-belt-local-gear | solved (3/3) | 135.36 / 135.36 | 0 | 97.7199 | 0 |
| add-inserter-local-gear | solved (3/3) | 135.36 / 135.36 | 0 | 97.7199 | 0 |
| add-belt-provider | solved (3/3) | 135.36 / 135.36 | 48.8599 | 146.58 | 0 |
| add-inserter-provider | solved (3/3) | 135.36 / 135.36 | 97.7199 | 195.44 | 0 |

Qualité maximale : `all`.
Archive : `/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/.git/quality-validation/artifacts/factoryplanner_2.2.39.zip`.
SHA-256 : `2c054a2deea347e1ef3f1ae3702250fc7595312184e7258fb9857d54354166be`.
Preuves : `/private/tmp/fp-flux-repro-fiu_om8w`.
