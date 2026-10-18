# Raccourci des technologies — 2.2.28

**Alt + clic gauche** ouvre désormais la technologie planifiée dans l’arbre natif depuis son objectif, sa recette ou son produit. Le même raccourci fonctionne dans la vue compacte. Les objets ordinaires conservent leur ouverture dans Factoriopédia.

Les menus contextuels et les infobulles détaillées utilisent la définition commune du raccourci. Le répartiteur des clics conserve les actions qui partagent une combinaison et sélectionne celle qui est visible pour l’objet. Les actions Technologie et Factoriopédia sont mutuellement exclusives sur une technologie, y compris si un prototype possède aussi une référence Factoriopédia.

## Vérifications

Dans Factorio 2.1.22, le test de technologie transmet de vrais évènements Alt + clic gauche à cinq boutons construits : objectif principal, recette et produit de ligne, recette et produit compacts. Il vérifie l’action sélectionnée avant d’appeler le traitement natif. Deux ingrédients ordinaires vérifient en complément le maintien de Factoriopédia, en vue principale et compacte. Le texte du raccourci des menus est comparé à la traduction générée pour Alt + clic gauche.

Le rendu du menu est inspecté dans une instance graphique isolée avec Space Age. Les sept suites passent : **80 vérifications dans 14 configurations**, comptées une fois par couple cas/configuration dans le journal du lancement complet, sans additionner les essais ciblés. Syntaxe Lua et différences vérifiées.

![Raccourci visible dans le menu](images/quality/ui-2.2.28-technology-shortcut.png)

## Livraison

Archive : `factoryplanner_2.2.28.zip`, générée avec `tests/validation/package.py`. Lien versionné ajouté au dossier des mods Factorio 2.1 en conservant les précédents. Quitter complètement puis relancer Factorio pour charger cette version.

SHA-256 : `7333f8bce37807097573886b7f771e9ddb66a55ff38d497f3201a89e692edf56`.
