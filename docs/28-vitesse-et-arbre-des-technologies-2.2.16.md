# Vitesse et arbre des technologies — 2.2.16

Le panneau **Utilitaires → Bonus de recherche et de productivité** propose désormais **Lab Research Speed**. La colonne Current affiche le bonus de la force ; Custom permet de le remplacer pour cette usine. Vide suit le bonus actuel de la force, zéro le neutralise, 100 représente +100 %. Le recalcul intervient à la fermeture des Utilitaires, comme pour les bonus de productivité existants.

Ce bonus multiplie la vitesse du laboratoire après les effets des modules et de sa qualité. Il reste indépendant de la productivité de recherche. Il est conservé dans les sauvegardes et exports ; l’import des bonus depuis une autre usine le copie également. Les anciennes usines sans valeur personnalisée continuent à utiliser le bonus de la force.

Le menu contextuel des recettes et produits de technologie propose **Ouvrir la technologie**, y compris sur l’objectif du haut et dans la vue compacte. L’action appelle `LuaControl.open_technology_gui` avec le nom de la technologie planifiée. L’API a été vérifiée dans la documentation fournie avec Factorio 2.1.21 ; l’ouverture sur la bonne technologie a aussi été vérifiée graphiquement. Les objets ordinaires ne proposent pas cette action.

## Validation

Méthode : exécution des six suites natives dans une instance isolée de Factorio 2.1.21. Les nombres comptent les couples cas/configuration du dernier lancement complet, sans additionner les relancements : **67 vérifications réussies dans 13 configurations**. Le premier lancement avait un échec du test existant `testQualityFurnaceInputs` : le four en acier n’avait pas terminé sa première fabrication. Le test isolé, la suite normale de la version 2.2.15 intacte et le second lancement complet passent. La cause de cette intermittence reste à établir ; aucune modification du test de four n’est incluse.

Le test de technologie vérifie un bonus de force de +50 %, remplacé par +100 % puis zéro, puis rétabli en effaçant le champ. Pour une unité de 30 secondes demandée chaque seconde, cela donne respectivement 15, 30 et 20 laboratoires. Il contrôle aussi la sérialisation et la désérialisation du bonus ainsi que cinq chemins de menu effectivement construits : recette, produit et objectif principal, puis recette et produit compacts.

La validation sur de vraies sauvegardes passe ses quatre étapes : ancienne version, migration, rechargement et retrait du mod. Le bonus personnalisé +100 % est explicitement contrôlé après rechargement. Syntaxe Lua et différences vérifiées.

Le lancement graphique ciblé avec Space Age a produit les captures ci-dessous, inspectées après génération. L’action native est appelée en fin de capture pour laisser les images précédentes se terminer avant la pause du menu de recherche. Les menus compacts sont contrôlés par les tests, sans capture dédiée. L’ensemble pYanodon complet n’a pas été exécuté dans cette validation.

## Rendu vérifié

![Vitesse de recherche dans les Utilitaires](images/quality/ui-2.2.16-laboratory-speed.png)

![Action du menu contextuel](images/quality/ui-2.2.16-technology-context-menu.png)

![Technologie planifiée sélectionnée dans l’arbre natif](images/quality/ui-2.2.16-technology-tree.png)

## Livraison

Archive construite par `tests/validation/package.py` : `factoryplanner_2.2.16.zip`. Elle est ajoutée par lien symbolique au dossier des mods de l’instance Factorio 2.1 ; les anciennes archives sont conservées. Un redémarrage du jeu charge cette version.

SHA-256 : `78045c57b5fc5ce2c8322b8e776826cacfb0bd92775c9220374ccd75bee44785`.
