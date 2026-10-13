# Livraison des choix de flux dans Simplex

Le bas de page permet maintenant de choisir les contraintes par objet et qualité, avec recalcul immédiat. La sélection privilégie les flux de la dernière recette, puis les réglages explicites et les autres objets. Les choix restent accessibles lorsque le calcul échoue.

## Utilisation

- **Clic gauche** : contraint → libre, ou tout autre état → contraint. Contraint interdit apport et surplus extérieurs ; libre autorise les deux.
- **Clic droit** : ouvrir ou fermer la ligne secondaire. Elle propose contraint, libre, apport uniquement, surplus uniquement et retour aux règles par défaut. Chaque changement recalcule immédiatement.
- Aucun bouton de validation. Les règles des flux non configurés restent celles du mod.
- Les objectifs de production restent distincts des surplus. Une qualité ne peut pas compenser une autre qualité.

Les choix concernent le bilan extérieur du plan principal, également lorsqu’une ligne est représentée par un sous-étage proportionnel. Ils n’ouvrent pas automatiquement les flux internes d’un sous-étage et ne remplacent pas son contrat proportionnel.

## Vérification

Méthode : cas enregistrés par les suites du dépôt exécutés dans Factorio 2.1.21. Le corpus comprend sept cas de génération dans deux configurations, dix-huit de bibliothèque, seize de qualité dans deux configurations, deux de solveur et dix de vues dans six configurations : **53 cas dans 12 configurations**. Ce comptage porte sur les cas enregistrés, pas sur les assertions, les répétitions ni un pourcentage de couverture. Un parcours graphique ciblé contrôle les éléments GUI natifs et deux captures ; quatre processus indépendants contrôlent les sauvegardes réelles.

| Parcours | Résultat vérifié |
| --- | --- |
| Production liée fer/cuivre rare | Sans réglage, surplus de fer ; fer contraint seul, calcul impossible ; cuivre libre ou apport uniquement, cible atteinte avec complément de cuivre et sans surplus de fer. |
| Sens autorisé | Surplus uniquement ne permet pas d’importer ; un flux libre ne produit pas simultanément un besoin et un surplus artificiels dans le cas testé. |
| Clics GUI | Recalcul après clic gauche et changement du menu secondaire ; choix conservés après échec ; retour aux règles par défaut sans validation. |
| Identité | Badge rare sur les contrôles ; réglage peu commun indépendant et conservé lorsqu’il est inactif. |
| Sous-étage | Bilan externe du producteur proportionnel conservé avec les mêmes contraintes. |
| Duplication et échanges | Table indépendante dans la copie ; politiques conservées après export/import. Le format 2 est utilisé pour les exports avec réglages, afin que les anciennes versions de cette branche qui ne reconnaissent que le format 1 les refusent. Les anciens exports au format 1 restent importables. |
| Sauvegarde | Migration depuis l’officielle 2.1.18, création des choix, réouverture dans un nouveau processus et retrait d’une qualité de test : quatre sauvegardes réelles vérifiées. |
| Non-régression | Suites ordinaires, minage réel avec qualité, recyclage et petits débits passent. |

Le premier rendu a provoqué une exception de style : un alignement horizontal était appliqué à un conteneur vertical. Il a été remplacé par un espacement vertical, puis contrôlé en jeu. Un premier passage du nouveau test modifiait aussi les recherches infinies au tick du contrôle de minage ; le test ne relance désormais les recherches que si la qualité requise est encore verrouillée. Le contrôle du minage passe après cette correction.

Les captures montrent le bas de page réel ; les notifications natives de succès occupent une partie du centre de l’écran, sans masquer les contrôles du bas de page : [sélection directe](images/quality/flows.png), [réglage secondaire](images/quality/flow-direction.png).

Le parcours de sauvegarde est consigné dans `.git/quality-validation/fp-quality-persistence-jn_bejf2/report.md`. Le fichier source `tests/test.zip` conserve son objet Git `cb641aad6caf6652588bf1df830cb0c171b82bd6` ; les sauvegardes personnelles ne sont pas utilisées.

## Archive disponible

L’archive de développement **2.2.0** a été régénérée. Son intégrité ZIP, la correspondance de chaque fichier source du mod et son chargement par Factorio sont vérifiés. Le lien symbolique existant dans le dossier des mods pointe vers cette archive mise à jour ; l’ancienne archive officielle 2.1.18 est conservée.

SHA-256 : `fe95df981000dab059616a87eefc21b0fc4cd598b2cb75e92905bd98e9d73cdf`.

Le moteur et les interactions sont commités séparément : `dc67ae98`, puis `513ebb37`. Aucune publication, aucun push et aucune modification du fork local de référence ne sont effectués.

## Limites conservées

La fonction d’optimisation des surplus n’a pas été remplacée : les réglages définissent les bilans autorisés, puis Simplex conserve ses priorités existantes. Les très grands plans et les couplages complexes de sous-étages ne sont pas annoncés comme validés. Le support qualité de Gauss reste différé, ainsi que les autres limites A–G décrites dans le bilan général.

## Incident de lecture après mise à jour du ZIP

Le journal de l’instance personnelle indique un lancement à 00:44:20 le 13 octobre, puis une erreur de lecture du paquet en rechargeant `_autosave1.zip`, après plusieurs heures dans le même processus. Le ZIP avait été réécrit à 03:45:01. Son intégrité, ses fichiers requis et son chargement dans un nouveau processus sont conformes ; l’hypothèse retenue est que le jeu conservait les informations de l’ancienne archive. La réécriture en place par le script de construction a exposé cette session au changement de contenu.

La récupération consiste à quitter complètement Factorio et relancer l’instance, puis recharger la sauvegarde. Le retour au menu n’ouvre pas un nouveau processus. Aucune sauvegarde personnelle n’est modifiée par cette correction ; la récupération de la session personnelle reste à confirmer par l’utilisateur.

Le script de construction publie maintenant un ZIP complet et vérifié sous un nom qui n’existe pas encore. Une archive publiée avec la même version et un contenu différent est refusée ; une nouvelle version est nécessaire. Un contenu identique réutilise le fichier existant sans changer son inode ni sa date de modification. Trois tests Python contrôlent la publication, la réutilisation et le refus d’écrasement avec un lecteur ZIP déjà ouvert. L’archive 2.2.0 liée conserve son contenu et son SHA-256 précédemment vérifiés.
