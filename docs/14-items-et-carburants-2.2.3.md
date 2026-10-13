# Items du bas de page et carburants — 2.2.3

## Changements livrés

Les items configurés apparaissent en premier, puis les items non configurés de la dernière recette. Un item configuré qui appartient aussi à cette recette reste dans le premier groupe, sans doublon. Le carburant de sa machine figure désormais dans la dernière recette, avec sa qualité et, pour un fluide, son identité de température. Les libellés anglais du bas de page emploient « item » au lieu de « object ».

La disposition choisie conserve une seule ligne compacte, conformément à la première possibilité proposée par l’utilisateur. L’option de hauteur complète ajoutée dans le commit précédent est conservée.

![Ordre des groupes et charbon peu commun de la dernière chaudière](images/quality/ui-2.2.3-coal-power.png)

## Diagnostic de l’export utilisateur

**Méthode et périmètre :** un export utilisateur, importé exactement dans une instance isolée de Factorio 2.1.21 avec Space Age, qualité et recyclage. Les technologies sont débloquées pour rendre les références disponibles ; le bonus de productivité minière est ensuite fixé à zéro pour reproduire un état énergétique défavorable. L’export contient les réglages du plan, mais pas l’état de recherche de la partie personnelle : ce test ne prouve pas son bonus minier exact.

L’export contient une chaudière au charbon peu commun et un moteur à vapeur. Le charbon normal est libre et le charbon peu commun équilibré. Dans cet état, le solveur ne trouve pas de solution. La reproduction ne montre pas de mélange des qualités ni d’exception liée au carburant.

Les coefficients relevés sur la ligne de minage de cet export sont, **par foreuse et sans bonus minier** :

| Grandeur | Valeur |
| --- | ---: |
| Consommation électrique | 90 000 W |
| Charbon normal produit | 0,4046 item/s |
| Charbon peu commun produit | 0,01836 item/s |
| Valeur énergétique du charbon, lue dans le prototype natif | 4 000 000 J/item |
| Puissance du charbon peu commun disponible | 73 440 W |

Le dernier chiffre est calculé par `0,01836 × 4 000 000`. Même avant d’alimenter les autres machines du plan, cette fraction ne fournit pas les 90 kW nécessaires à sa propre foreuse. Mettre davantage de foreuses multiplie également leur consommation. Comme l’électricité est produite dans le plan et que le charbon peu commun est fermé aux apports, le solveur ne peut pas compléter arbitrairement cette énergie depuis l’extérieur.

Les modifications ont été appliquées et recalculées successivement sur ce même plan :

| Variante, bonus minier nul | Résultat |
| --- | --- |
| Export initial, chaudière peu commune uniquement | Aucune solution |
| Autoriser un apport de charbon peu commun avec le mode libre | Solution, avec apport de charbon peu commun |
| Rétablir le charbon peu commun équilibré | Aucune solution |
| Ajouter une chaudière au charbon normal en conservant la chaudière peu commune | Solution |

L’erreur transitoire observée est donc cohérente avec un bilan énergétique impossible dans l’état reproduit. La seconde chaudière permet d’utiliser les deux qualités. Aucun changement des règles du solveur n’a été nécessaire. L’influence d’un autre bonus minier impose de recalculer les coefficients ; les nombres ci-dessus ne doivent pas être présentés comme ceux de la partie personnelle sans vérification.

L’export utilisé est conservé localement dans `.git/quality-validation/coal-user-export.txt` et le journal dans `.git/quality-validation/coal-user-probe.log`. SHA-256 de l’export : `8f46c9d9300d7d26230795b88c3274e2762426662f1b90e03c435996295e5974`.

## Vérifications

Le comptage porte sur les cas enregistrés dans le banc de tests, pas sur les assertions ni sur la couverture. La suite qualité complète passe : **17 cas dans deux configurations**. Elle inclut :

- L’ordre des groupes et l’absence de doublon pour un item récent configuré.
- Le carburant rare d’une machine dans la dernière recette.
- Un cas minimal de production nette de 1 MW avec foreuses à modules de qualité et chaudières aux deux qualités de charbon. La chaudière peu commune seule est insuffisante ; les deux chaudières satisfont l’objectif, sans apport ni surplus des deux charbons équilibrés.
- Les vérifications existantes de minage réel, de carburant et de résidu qualifiés.

Le cas électrique a également passé dans le jeu avec rendu graphique. La capture ci-dessus a été ouverte et vérifiée : ordre des groupes, libellés et présence du carburant peu commun. Pour illustrer le groupe récent, le réglage de ce charbon est remis au défaut après les assertions du test ; l’équilibrage des deux qualités est vérifié avant cette capture.

Un premier essai du nouveau test redébloquait toutes les technologies déjà débloquées et modifiait la productivité infinie pendant la comparaison de minage réel. Le test a été corrigé pour ne débloquer les technologies que si la qualité rare est encore verrouillée ; la suite complète a ensuite été rejouée avec succès. Ce défaut concernait le scénario de test.

## Livraison

Archive : `.git/quality-validation/artifacts/factoryplanner_2.2.3.zip`.

SHA-256 : `8491c460b2155d2891b0c8e26870f71af395eba47c7109e82418836a46a8d46c`.

La version utilise un nouveau lien `factoryplanner_2.2.3.zip` dans le dossier personnel de mods Factorio 2.1. Les archives précédentes sont conservées. Quitter complètement Factorio puis relancer pour charger la nouvelle version.

Les changements portent sur l’interface et les tests : modèles, sauvegardes et règles du solveur restent inchangés. Le support qualité reste limité à Simplex et les sous-étages restent proportionnels.
