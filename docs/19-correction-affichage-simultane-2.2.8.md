# Correction du réglage des unités — 2.2.8

La présentation actuelle est conservée. Aucune des propositions de nouvelle disposition n’est appliquée.

Le clic sur « Afficher deux unités simultanément » déclenchait un rafraichissement de la vue compacte même lorsqu’elle n’avait jamais été construite. L’accès à `compact_elements.name_label` provoquait alors une erreur irrécupérable. Le test ajouté reproduit la même erreur et la même trace avec les sources 2.2.7.

Le réglage rafraichit désormais la vue compacte uniquement lorsqu’elle est affichée, via `compact_dialog.is_in_focus`. Une vue cachée reprend les réglages courants à son ouverture, selon son fonctionnement existant.

## Vérification

Les vérifications utilisent les évènements GUI réels de Factorio dans une copie temporaire du mod et une instance isolée, sans charger de sauvegarde personnelle. Le nouveau cas active et désactive le réglage dans quatre états : vue compacte jamais construite, construite mais cachée, affichée, puis détruite avec des références périmées.

Avant correction, ce cas échoue sur `compact_dialog.lua:451`, comme le signalement utilisateur. Après correction, la suite `views` passe ses 11 cas dans 6 configurations. La syntaxe des fichiers Lua modifiés passe `luac -p`.

Ces tests vérifient le comportement et les éléments GUI ; ils ne constituent pas une inspection visuelle de la partie personnelle.

L’archive 2.2.8 est distincte des anciennes versions. Quitter complètement Factorio puis le relancer pour charger la correction.
