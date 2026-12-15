# Fusion de Factory Planner 2.1.23 dans le fork qualité

La version du fork **2.2.46** intègre le tag publié `v2.1.23` (`9ea2669c`) sur la base de la **2.2.45** (`5d66d235`). Le minimum de Factorio passe à **2.1.26**. [Version officielle](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.23)

Le calcul garde l’invalidation ciblée du fork. L’édition d’un diffuseur dans un sous-étage déplié déclenche le recalcul de cet étage, et le bloc voisin conserve son résultat en cache. Le recalcul invalide aussi l’index de recherche de la fabrique.

La recherche globale trouve les noms traduits jusque dans les sous-étages repliés. Le survol distingue toujours les qualités et les températures. La vue compacte garde la pipette au clic gauche avec un curseur vide et permet de poser un filtre avec un plan en main. Les nouvelles descriptions des combinateurs accompagnent les signaux qualifiés et le mode Quantité totale.

## Comparaison des chaines

Méthode. Sur Factorio **2.1.27**, neuf exports et deux variantes de diagnostic, deux profils de recherche et trois imports neufs par combinaison donnent **66 comparaisons par paires**. La référence et le candidat utilisent les mêmes réglages et lieux. Les résultats structurés de chaque paire sont exactement égaux, y compris les débits cibles, les entrées, les excédents et les nombres de machines. Les sept exports valides et les deux variantes atteignent leurs objectifs. Les deux exports anciens qui utilisaient des références de recherche obsolètes gardent leur statut invalide. [Tableau par export](verification/integration-2.1.23/chaines.md)

Le lanceur `tests/validation/upstream-update.py` accepte le dossier d’une exécution antérieure avec `--reference`. Il vérifie chaque paire, avec une tolérance relative de 10⁻⁶ et absolue de 10⁻⁸, et renvoie un échec si un champ comparé diffère au-delà de ces seuils.

## Vérifications complémentaires

- **208 cas sur 39 configurations** passent en natif sur Factorio 2.1.27. Le total compte chaque cas une fois par suite et configuration. Le résultat de la suite GUI finale remplace celui de son exécution précédente. Les essais ponctuels et les chargements du ZIP ne sont pas inclus.
- Trois instances ont ouvert la sauvegarde de la fabrique rare et vérifié les objectifs et les étages sur trois recalculs chacune. La sauvegarde source a gardé son SHA-256 `cc9def814e5137a754ee20e2f67d88fe1388ff405ff5db339633d4d9123e7252`.
- Le validateur français a contrôlé l’intégralité des **913 entrées**. Le ZIP a chargé les scénarios de blocs et de qualités en français et en anglais. La vue principale, la vue compacte et l’édition d’un objectif qualifié ont été inspectées sur le rendu natif.
