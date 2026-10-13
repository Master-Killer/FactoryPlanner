# Qualité des lignes de consommation — 2.2.4

La première proposition retenue est livrée : une ligne de consommation conserve le badge de qualité sur sa recette, mais n’affiche plus le sélecteur direct à côté. Les lignes de production conservent leur sélecteur.

Pour réorienter volontairement une consommation vers une autre qualité, ouvrir la configuration en cliquant sur sa machine, puis modifier **Recipe input quality**. Confirmer applique le changement aux ingrédients de la recette et recalcule le plan. Annuler conserve la qualité initiale. Le réglage est séparé de la qualité de la machine ; son infobulle explique qu’il change le flux consommé.

## Rendu natif

Ces deux captures de Factorio 2.1.21 montrent une production normale, une consommation rare et le réglage déplacé dans sa configuration. Elles ont été ouvertes et vérifiées.

![Badge seul sur la ligne de consommation](images/quality/ui-2.2.4-consumption-table.png)

![Réglage de la qualité dans la configuration](images/quality/ui-2.2.4-consumption-settings.png)

## Vérifications

Le comptage concerne les cas enregistrés dans le banc de tests, pas les assertions ni la couverture : la suite qualité passe avec **18 cas dans deux configurations**. Le nouveau cas vérifie le sélecteur conservé sur la production, son absence sur la consommation, le badge rare, l’annulation sans modification, la confirmation avec modification des ingrédients et l’indépendance de la qualité de la machine. Il a également été rejoué avec rendu graphique dans une instance isolée, sans sauvegarde personnelle.

Le commit d’implémentation est `afab96ec`. Le changement porte sur les contrôles et leur emplacement ; les règles de calcul et le format des sauvegardes restent identiques.

## Livraison

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.4.zip`.

SHA-256 : `ba3ca1b51d0c21eb82679830fe3049fb23919f636f66bc8b916e4ee635319120`.

Un nouveau lien `factoryplanner_2.2.4.zip` dans le dossier personnel de mods Factorio 2.1 permet de charger cette version. Les archives antérieures sont conservées. Quitter complètement Factorio puis relancer.
