# Périodes de production — 2.2.9

Les deux vues utilisent trois petits boutons juxtaposés `/s`, `/min`, `/h`, placés avant les modes d’affichage. Le choix actif est coloré selon le style existant du mod. Le commutateur seconde/minute de la vue principale est remplacé ; la vue compacte dispose du même sélecteur.

La période est commune aux deux vues et mémorisée dans les préférences du joueur. L’heure correspond à 3600 secondes. Elle s’applique aux débits par période, aux piles, aux wagons et aux fusées. Les modes explicitement en `/s`, notamment objets/s/machine, conservent leur unité. Le changement de période ne modifie pas les objectifs ni les valeurs du calcul.

Les exports de préférences utilisent le format 8. Les formats 5, 6 et 7 restent acceptés. Les boutons utilisent les abréviations fixes `/s`, `/min`, `/h` ; les nouvelles unités et l’infobulle sont disponibles en français et en anglais.

## Vérification

Les tests déclenchent les évènements GUI réels de Factorio 2.1.21 dans une copie temporaire du mod et une instance isolée, sans charger de sauvegarde personnelle. Le nouveau cas clique les trois périodes depuis chacune des vues, vérifie leur synchronisation, les conversions de débits, les libellés, la conservation de l’objectif, l’export/import, le rechargement des préférences et le refus d’une période invalide. Il couvre aussi la vue compacte absente et la vue principale détruite.

Toutes les suites natives passent. La syntaxe des fichiers Lua modifiés et du script de test est contrôlée. Une exécution graphique séparée a produit des captures effectivement inspectées des deux vues, avec `/h` sélectionné. Ces captures vérifient la disposition à la résolution de test ; elles ne constituent pas une inspection de la partie personnelle ni de toutes les résolutions possibles.

### Vue compacte

![Sélecteur de période dans la vue compacte](images/quality/ui-2.2.9-timescale-compact.png)

### Vue principale

![Sélecteur de période dans la vue principale](images/quality/ui-2.2.9-timescale-main.png)

La nouvelle archive 2.2.9 conserve les anciennes versions. Quitter complètement Factorio puis le relancer pour charger la modification.
