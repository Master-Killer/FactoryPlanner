# Noms automatiques des districts — 2.2.15

Le nom par défaut suit désormais le nom localisé de la planète choisie. Les noms personnalisés restent fixes. Effacer le champ de renommage rétablit le suivi automatique ; son infobulle explique ce comportement.

Le nom affiché est commun à la liste des districts, à l’en-tête du district sélectionné et au sélecteur de district des usines. La planète et les calculs de production conservent leur fonctionnement existant.

Les anciens districts ne mémorisaient pas si « Nauvis » avait été saisi ou laissé par défaut. Ce nom historique est donc traité comme automatique ; les autres noms sont conservés. Un nom « Nauvis » saisi explicitement dans cette version est bien personnalisé.

## Validation

Les suites dimensions, generator, lib, quality, solver et views passent dans une copie isolée. Le test ciblé utilise les vrais évènements de changement de localisation et de confirmation du nom : changements successifs de planète, nom personnalisé, nom explicitement identique à l’ancien défaut, effacement et anciens districts. Les légendes de la liste, de l’en-tête et du sélecteur d’usines sont contrôlées. Syntaxe Lua et différences vérifiées.

Le rendu graphique Factorio a été inspecté avec une localisation synthétique nommée Aquilo : le district automatique affiche Aquilo et le district personnalisé conserve « Usine polaire ». Cette fixture vérifie l’affichage, sans simuler les conditions de production d’Aquilo.

La 2.2.15 part de la livraison 2.2.14 de l’autre session, terminée avant sa préparation. Elle conserve son sélecteur de technologies et le retour des chiffres en bas des icônes, sans remplacer les anciennes archives.
