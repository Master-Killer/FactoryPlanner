# Validation de Factory Planner 2.2.41

Les tests natifs réimportent chaque export trois fois par variante, en instance isolée sans son. Les essais qualité utilisent soit toutes les technologies, soit un plafond vérifié à rare avec épique et légendaire verrouillés. La suite du dépôt compte chaque cas une fois dans sa configuration. Elle passe intégralement avec **200 tests dans 38 configurations**.

| Scénario du ZIP final | Résultat |
| --- | --- |
| Suppression du dernier usage des engrenages | Règle retirée, puis ajout du convoyeur résolu |
| Suppression de leur recette avec convoyeur encore présent | Règle locale conservée |
| Convoyeur ou bras et fournisseur dans un autre bloc | Objectif atteint, sans import global d’engrenages |
| Premier export plafonné à rare | Surplus de minerais inhabituel et rare affichés |
| Dernier export plafonné à rare, avec ou sans modules | Objectif atteint dans chaque variante testée |
| Dernier export avec toutes les qualités | Objectif atteint et surplus épique et légendaire affichés |

Les variantes de qualité couvrent les réglages par défaut, l’autorisation explicite de sortie, la consommation supplémentaire et les témoins de l’ancien diagnostic. La sauvegarde personnelle n’a pas servi à ces essais.

Rapports du ZIP final en [français, plafonné à rare](preuves/2.2.41-dernier-export-rare.md) et [anglais, toutes qualités](preuves/2.2.41-dernier-export-toutes-qualites.md). Voir aussi le [premier export](preuves/2.2.41-premier-export-rare.md) et les [échanges entre blocs](preuves/2.2.41-flux.md).

![Ajout du bras et entrée d’engrenages calculée dans la sous-usine](images/2.2.41-bras-et-engrenages.png)

SHA-256 du ZIP validé et installé localement `692056670f1fede4a391aedb9816daa261e72584ce130bd467ec6af1d4652d7c`.
