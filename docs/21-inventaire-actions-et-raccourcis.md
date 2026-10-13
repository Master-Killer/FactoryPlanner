# Actions et raccourcis : inventaire et choix de rétablissement

**État vérifié le 13 octobre 2026.** Version personnelle : **2.2.9**, commit `17948b6b`. Dernière version officielle publiée : **2.1.18**, le 2 octobre. Branche amont vérifiée au commit `adff94b6`, du 11 octobre. Ce rapport ne modifie aucune action du mod.

## Méthode et périmètre

Analyse statique des définitions d’actions, de leurs gestionnaires, de leurs conditions de disponibilité et de l’historique Git. Comparaison avec les versions antérieures aux changements, le tag officiel 2.1.18 et la branche amont actuelle. Le périmètre couvre les chaines du panneau gauche, les étapes, leurs machines/modules/diffuseurs et les produits associés ; les réglages de solveur sont inclus lorsqu’une disparition peut être confondue avec celle d’un raccourci.

Pour GitHub, lecture de **915 entrées uniques : 776 tickets et 139 demandes de fusion**, issues de la pagination REST complète, puis dédupliquées par numéro. Les **60 tickets ouverts** ont été examinés par sujet ; les descriptions pertinentes et les commentaires décisifs ont été lus intégralement. Les comptes incluent les entrées publiques accessibles, pas les tickets supprimés. Les changements de comportement ont été vérifiés contre le code, et non déduits d’un titre de ticket. Aucun `gh` n’a été utilisé.

Les raccourcis ci-dessous sont les valeurs par défaut déclarées par le mod, pas un relevé de vos touches personnalisées. `Ctrl` désigne le modificateur nommé `control` dans les sources ; sa présentation peut dépendre de votre configuration. `Q` reprend la commande pipette du jeu, dont c’est la touche par défaut. Les touches d’action ciblent le bouton survolé, pas nécessairement la chaine actuellement sélectionnée. [Commandes de Factorio](https://wiki.factorio.com/Controls).

**Limites :** pas de reproduction de chaque action dans une partie pour cet audit. Le tableau de projet public renvoyait sa page générale sans les cartes exploitables ; les priorités et dates de livraison ne sont donc pas attestées. Les statuts GitHub sont ceux du relevé de ce jour. Un ticket ouvert exprime une proposition, pas un engagement de livraison.

## 1. Les changements qui expliquent le mieux la perte de repères

| Action | Avant | Maintenant dans votre 2.2.9 | Qualification |
|---|---|---|---|
| Déplacer une chaine | Flèches haut/bas ; clic = une place, `Ctrl` = cinq places, `Maj` = jusqu’au bout | Bouton de prise, puis clic sur une position de dépôt | **Gestes supprimés**, action conservée |
| Déplacer une étape | Même système de flèches et modificateurs | Prise/dépôt, au sein du même étage | **Gestes supprimés**, action conservée |
| Supprimer chaine/recette/module/diffuseur/produit | `Ctrl + clic droit` | `Retour arrière` ou `Suppr` au survol, ou menu contextuel | **Invocation remplacée** |
| Couper recette/module/diffuseur/produit | Pas d’action dédiée | `Ctrl + clic droit` | **Action ajoutée**, occupant l’ancien geste de suppression |
| Mettre en curseur | `Alt + clic droit`, comportement regroupé | Pipette `Q`, combinateur `C`, filtre par clic gauche en vue compacte | **Action scindée**, ancien geste supprimé |
| Parcourir les modes d’affichage | `Ctrl + →` et `Ctrl + ←` | Clic sur les boutons ; pas de raccourci de parcours | **Raccourcis réellement supprimés** |
| Coller sur une recette/un sous-étage | Remplacement de la cible dans l’ancien fonctionnement | Insertion dans le sous-étage ; une recette simple est transformée en sous-étage avant collage | **Sémantique changée** |
| Dupliquer une chaine archivée | Ancien gestionnaire autorisant le clonage d’une chaine valide, en copie non archivée | Action désactivée pour une chaine archivée | **Restriction ajoutée** |
| Pourcentage d’une étape | Champ de pourcentage optionnel | Champ et prise en charge supprimés | **Fonction supprimée**, pas seulement un raccourci |
| Fixer un nombre de machines sur une étape | Limite dans le réglage de la machine | Nombre de machines dans la définition d’un produit principal | **Fonction déplacée et portée réduite** |
| Nombre total de diffuseurs | Total absolu, avec mode de sélection associé | Ratio relatif au nombre de machines | **Configuration remplacée** |

Les deux premières transformations sont livrées en **2.1.12 pour les chaines**, puis **2.1.13 pour les recettes et districts**. La séparation des actions de curseur, la nouvelle suppression et la coupe arrivent en **2.1.14**. Les pourcentages et le total de diffuseurs changent en **2.1.15**. Les raccourcis de parcours des vues et les limites par machine disparaissent avec les changements de **2.1.16**. [2.1.12](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.12), [2.1.13](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.13), [2.1.14](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.14), [2.1.15](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.15), [2.1.16](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.16).

### Ce qui a réellement disparu des déplacements

L’ancien code décidait directement du déplacement : une place sans modificateur, cinq avec `Ctrl`, et jusqu’à l’extrémité avec `Maj`. Le système actuel permet de choisir une destination éloignée, mais il n’expose plus ces trois gestes rapides. En déposant, le bouton indique « au-dessus » ou « au-dessous » selon sa position par rapport à l’objet pris. Malgré une formulation simplifiée dans le journal de version, **le code actuel distingue bien les deux positions**. Un autre clic/action peut abandonner l’objet pris. [Changement des chaines](https://github.com/ClaudeMetz/FactoryPlanner/commit/1cc71933), [changement des étapes](https://github.com/ClaudeMetz/FactoryPlanner/commit/63095715).

### Trois changements plus anciens à ne pas oublier

| Souvenir possible | Situation vérifiée | Conséquence |
|---|---|---|
| `Ctrl + clic gauche` pour ajouter une recette immédiatement dessous | Ce geste a été retiré lors de l’arrivée des températures de fluides en 2025 ; l’action subsiste dans le menu | Bon candidat à un nouveau raccourci, sans réécrire l’action |
| `Ctrl + clic droit` pour rétablir une machine par défaut | L’action directe a été retirée en 2024 ; le bouton de réinitialisation existe dans la fenêtre de machine | On peut réexposer le comportement existant |
| Clic droit sur machine/module/diffuseur pour les modifier | Avec les menus contextuels de 2024, l’édition est passée au clic gauche ; le clic droit ouvre les actions | Réattribuer le clic droit supprimerait son accès au menu sur cette cible |

Sources : [températures et retrait du raccourci d’insertion](https://github.com/ClaudeMetz/FactoryPlanner/commit/63653203), [réinitialisation déplacée dans les fenêtres](https://github.com/ClaudeMetz/FactoryPlanner/commit/bdb42a49), [arrivée des menus contextuels](https://github.com/ClaudeMetz/FactoryPlanner/commit/52a9c47a).

## 2. Inventaire actuel : une chaine entière

Les gestes sur le nom ciblent **la chaine sous la souris**. Les boutons de la barre ciblent généralement **la chaine sélectionnée**.

| Action | Accès actuel | Disponibilité / portée |
|---|---|---|
| Sélectionner la chaine | Clic gauche sur son nom | Affiche son plan |
| Modifier son nom et ses propriétés | `Ctrl + clic gauche` sur son nom ; menu ; bouton de modification | La fenêtre propose aussi le changement de district |
| Dupliquer | `Maj + clic gauche` sur son nom ; menu | Chaine valide et non archivée ; copie insérée après l’originale |
| Supprimer | `Retour arrière`/`Suppr` sur son nom ; menu ; bouton poubelle | Une chaine active est mise en archive avant suppression différée ; depuis l’archive, la suppression est immédiate |
| Archiver / désarchiver | Bouton d’archivage de la barre | Ne fait pas partie des quatre actions du menu sur le nom |
| Afficher l’archive | Bouton d’ouverture/fermeture de l’archive | Liste séparée des chaines actives |
| Réordonner | Bouton de prise, puis bouton de destination | Même liste/district ; pas de pas rapides 1/5/extrémité |
| Créer une chaine | Bouton `+` | `Maj` inverse temporairement le choix entre création par nom et par produit, selon la préférence |
| Importer / exporter | Boutons dédiés | Ce n’est pas le presse-papiers des étapes |
| Chercher une chaine | Bouton de recherche ; commande de recherche du jeu | La recherche n’est plus un champ permanent |
| Consulter besoins de construction, notes et plans utilitaires | Bouton Utilitaires dans l’en-tête de production | Certaines fonctions choisissent chaine entière ou étage courant |

**Il n’existe pas actuellement de commandes sur le nom de la chaine pour appliquer les défauts à toutes ses étapes, supprimer tous ses modules ou améliorer toutes ses machines.** Le vieux ticket général proposant ces actions n’atteste pas une fonctionnalité supprimée : il s’agit d’idées non livrées sous cette forme. [Ticket général fermé #64](https://github.com/ClaudeMetz/FactoryPlanner/issues/64#issuecomment-4868120556).

Vérification locale : [actions de la liste](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/main/factory_list.lua:490), [barre de la liste](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/main/factory_list.lua:292), [utilitaires](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/dialogs/utility_dialog.lua:81).

## 3. Inventaire actuel : une étape et ses composants

### Icône de recette

| Action | Accès actuel | Points à connaitre |
|---|---|---|
| Ouvrir ou créer un sous-étage | Clic gauche ; menu | Crée un sous-étage si nécessaire ; indisponible sur une recette consommatrice dans votre branche |
| Activer / désactiver | `Ctrl + clic gauche` ; menu | Ce geste n’a pas été supprimé |
| Copier l’étape ou son sous-étage | `Maj + clic droit` ; menu | Copie la structure réelle, pas seulement l’icône |
| Coller | `Maj + clic gauche` ; menu | Insère dans un sous-étage ; peut créer ce sous-étage |
| Couper | `Ctrl + clic droit` ; menu | Copie puis retire l’étape |
| Supprimer | `Retour arrière`/`Suppr` au survol ; menu | Retire l’étape sans la copier |
| Ouvrir Factoriopedia | `Alt + clic gauche` ; menu | Selon l’existence d’une entrée pertinente |
| Réordonner | Bouton de prise/dépôt de la ligne | Ne déplace pas une ligne vers un autre étage |
| Marquer comme réalisée | Case de la colonne optionnelle | Information de suivi, distincte de l’activation de la recette |
| Ajouter un commentaire | Colonne optionnelle | Activable dans les préférences |

La recette qui définit un sous-étage a des protections supplémentaires : suppression, coupe et collage sont désactivés ; son déplacement est bloqué. Une chaine archivée bloque les modifications. Le bouton de collage de l’en-tête permet aussi d’ajouter une copie dans l’étage courant. Un bouton distinct transforme le sous-étage courant en nouvelle chaine. Ces deux boutons ne sont pas de nouvelles opérations ajoutées par cet audit.

### Machine, diffuseur et modules

| Cible | Clic gauche | `Maj + droit` / `Maj + gauche` | `Ctrl + droit` | Touches au survol | Autre accès |
|---|---|---|---|---|---|
| Machine | Configurer | Copier / coller | Aucune action directe actuelle | `Q` : pipette | `Alt + gauche` : Factoriopedia ; réinitialisation dans la fenêtre |
| Diffuseur | Configurer | Copier / coller | Couper | `Q` : pipette ; `Suppr` : supprimer | `Alt + gauche` : Factoriopedia |
| Module | Ouvrir la configuration de son propriétaire | Copier / coller | Couper | `Q` : pipette ; `Suppr` : supprimer | `Alt + gauche` : Factoriopedia |
| Emplacement vide de module/diffuseur | Configurer | `Maj + gauche` : coller | — | — | Pas le même menu qu’un composant existant |

La copie de machine transporte sa configuration ; il faut donc distinguer « copier une machine configurée » de « obtenir son objet dans le curseur ». Réinitialiser et enregistrer comme défaut sont également deux opérations différentes : l’une relit les défauts, l’autre les modifie.

### Produits et ingrédients d’une étape

| Action | Accès actuel | Restrictions utiles |
|---|---|---|
| Ajouter une recette en fin d’étage | Clic gauche ; menu | Pour les ingrédients/coproduits concernés ; pas pour chaque icône indistinctement |
| Ajouter une recette juste dessous | **Menu uniquement**, pas de raccourci défini | Sur les ingrédients/coproduits et carburants concernés |
| Choisir une température | `Ctrl + clic gauche` ; menu | Ingrédient fluide avec plusieurs températures disponibles |
| Copier | `Maj + clic droit` ; menu | Copie l’objet et le débit, pas l’étape complète |
| Coller une température compatible | `Maj + clic gauche` ; menu | Là où l’édition de température est proposée |
| Prioriser | `Ctrl + clic droit` ; menu | Solveur séquentiel ; produit d’une ligne productrice ou ingrédient d’une ligne consommatrice |
| Pipette | `Q` ; menu | Cible adaptée au curseur |
| Mettre le débit en combinateur | `C` ; menu | Cible adaptée ; action différente de la pipette |
| Factoriopedia | `Alt + clic gauche` ; menu | Selon l’entrée disponible |
| Modifier le carburant | Menu sur le carburant, ou fenêtre de machine | Pas de raccourci direct dédié |

### Produits principaux en haut du plan

Ils suivent une logique distincte : **clic gauche = ajouter une recette**, **`Ctrl + clic gauche` = modifier l’objectif**, `Maj + droit/gauche` = copier/coller, `Ctrl + droit` = couper, `Suppr` = supprimer. Leur déplacement gauche/droite passe par le menu. C’est ici que l’on peut définir un objectif par nombre de machines depuis 2.1.16, avec prise en charge étendue aux solveurs matriciels en 2.1.17. Ce n’est pas une limite arbitraire sur n’importe quelle étape intermédiaire. [2.1.17](https://github.com/ClaudeMetz/FactoryPlanner/releases/tag/v2.1.17).

Vérification locale : [actions d’étape et composants](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/main/production_handler.lua:449), [produits principaux](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/main/item_boxes.lua:394), [boutons d’étage](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/main/production_box.lua:214).

## 4. Vue compacte et raccourcis transversaux

La vue compacte reste orientée vers la construction : elle n’expose pas toute l’édition de la vue principale. Sur machines, modules et diffuseurs : pipette `Q` et Factoriopedia `Alt + clic gauche`. Sur les objets : clic gauche pour configurer le filtre d’une entité tenue, `Q` pour la pipette, `C` pour le combinateur. Sur la recette : ouverture d’un sous-étage **déjà existant** et Factoriopedia. Copier, couper, supprimer et éditer chaque composant n’y sont pas proposés comme dans le grand tableau. Cette différence ne doit pas être interprétée comme la suppression globale de ces actions.

| Fonction | Raccourci déclaré |
|---|---|
| Ouvrir/fermer Factory Planner | `Ctrl + R` |
| Basculer vers la vue compacte | `Ctrl + Maj + R` |
| Pause | `Ctrl + P` |
| Rafraichir la production | `R` |
| Remonter d’un étage | `Alt + ↑` |
| Revenir à l’étage principal | `Maj + Alt + ↑` |
| Historique de navigation précédent/suivant | `Maj + Alt + ←/→` |
| Déplier/replier les sous-étages | `Maj + F` |
| Confirmer une fenêtre | Entrée / Entrée du pavé numérique ; commande de confirmation du jeu |
| Calculatrice | `Ctrl + Maj + C` |
| Recherche | Commande de recherche du jeu |
| Parcourir les modes d’affichage | **Aucun actuellement** ; anciens `Ctrl + ←/→` supprimés |

Les nouvelles touches `Suppr`, `C` et les raccourcis transversaux se règlent dans les commandes de Factorio. En revanche, les combinaisons fixes comme `Maj + clic droit` ne sont pas personnalisables dans les préférences du mod. Le menu contextuel est ouvert par un clic droit **sans modificateur**. Il masque les actions sans pertinence, grise les actions temporairement indisponibles et explique certaines restrictions. Les infobulles ordinaires n’affichent que les actions principales ; une action peut donc exister sans y être listée.

Vérification locale : [définition des touches](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/prototypes/hotkeys.lua:19), [gestion des clics et touches](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/event_handler.lua:220), [actions compactes](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/modfiles/ui/base/compact_dialog.lua:862).

## 5. Ce que l’amont prévoit réellement

### Nouvelles actions encore proposées ou en préparation

| Sujet | État vérifié | Ce que cela pourrait apporter | Niveau de certitude |
|---|---|---|---|
| Propager les défauts de machines/diffuseurs | [#784 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/784) | Appliquer un réglage sur la chaine, le district ou tous les plans | Proposition de l’auteur ; choix de compatibilité à résoudre |
| Utiliser un planificateur d’amélioration | [#891 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/891) | Améliorer les composants d’une chaine ou d’un étage à partir du planificateur | Interaction envisagée dans l’en-tête ou les utilitaires ; pas livrée |
| Actions sur une sélection d’étapes | [#98 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/98) | Déplacement, suppression et autres commandes groupées ; touches fléchées envisagées | Idée ancienne ; pas de système de sélection implémenté ici |
| Trier automatiquement les recettes | [PR #822 ouverte](https://github.com/ClaudeMetz/FactoryPlanner/pull/822) | Réordonner selon les dépendances | Algorithme proposé ; interface encore à concevoir selon sa description |
| Défauts propres à chaque district | [#680 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/680#issuecomment-3890008351) | Réglages propres à une planète/district | L’auteur ne s’attendait pas à y travailler rapidement |
| Pipette dans les sélecteurs d’objets/recettes | [#906 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/906) | Étendre `Q` à davantage de boutons | Ticket sans description détaillée ; portée exacte incertaine |
| Activer/désactiver un objectif produit | [#907 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/907) | Comparer plusieurs configurations d’un même plan | Demande utilisateur ; pas une commande livrée |
| Réintroduire le nombre de machines par recette | [#918 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/918#issuecomment-6063371635) | Retrouver certains usages de l’ancienne limite | L’auteur se dit ouvert à un retour, sans engagement |
| Ajuster un débit depuis un ingrédient/produit d’étape | [#418 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/418#issuecomment-5381860595) | Modifier directement une quantité depuis le tableau | Ancien mécanisme par pourcentages remis en cause ; variante par objectifs envisagée |
| Annuler/rétablir | [#68 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/68) | Historique des modifications | Architecture à définir ; distinct de la simple navigation précédent/suivant |
| Navigateur de recettes intégré | [#877 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/877) | Accès depuis les icônes, puis création de recettes/chaines | Fonction et invocation à concevoir |
| Construire automatiquement une chaine | [#94 ouvert](https://github.com/ClaudeMetz/FactoryPlanner/issues/94) | Ajouter les recettes nécessaires à partir d’un objectif | L’auteur le présente comme un objectif lointain et complexe |

Les projets de district ajoutent aussi des interactions envisagées : nouvelle organisation de la liste [#498](https://github.com/ClaudeMetz/FactoryPlanner/issues/498), lien explicite entre besoin du district et objectif d’une chaine [#878](https://github.com/ClaudeMetz/FactoryPlanner/issues/878), transfert entre districts [#879](https://github.com/ClaudeMetz/FactoryPlanner/issues/879), exclusion du bilan d’une chaine [#880](https://github.com/ClaudeMetz/FactoryPlanner/issues/880), accès aux chaines utilisant un objet [#881](https://github.com/ClaudeMetz/FactoryPlanner/issues/881). Leur invocation finale n’est pas définie.

### Ce qu’il ne faut pas attendre comme déjà promis

- **Personnalisation générale des raccourcis : non livrée.** Le ticket #131 a été regroupé dans #635, mais le commentaire de clôture du 10 septembre précise que la personnalisation et les actions de fabrication ont été laissées de côté. La refonte livrée apporte les touches au survol et les conditions d’action, pas un écran pour tout réattribuer. [Décision explicite](https://github.com/ClaudeMetz/FactoryPlanner/issues/635#issuecomment-5615735098).
- **Inversion clic gauche / Ctrl-clic sur les objectifs : proposition refusée.** La PR #794 a été fermée sans fusion ; l’auteur considérait ce réglage trop spécifique et voulait éviter une solution transitoire à maintenir. Elle ne constitue donc pas un changement que votre mise à jour aurait supprimé. [Discussion](https://github.com/ClaudeMetz/FactoryPlanner/pull/794#issuecomment-5083534037).
- **Retour d’« ajouter dessous » sur Ctrl-clic : refusé dans #588.** La préférence pour une action d’édition cohérente entre les boutons a été retenue. [Réponse de l’auteur](https://github.com/ClaudeMetz/FactoryPlanner/issues/588#issuecomment-3315185827).
- **Ancienne liste globale des défauts dans les préférences : refusée.** Le dernier commentaire sur #366 renvoie plutôt à la propagation #784. [Décision du 15 juillet 2026](https://github.com/ClaudeMetz/FactoryPlanner/issues/366#issuecomment-4983063499).
- **Ancien grand ensemble d’actions globales : #64 fermé sans réalisation générale.** La voie des actions sur sélection #98 est évoquée. Ce ne sont pas des commandes jadis livrées qu’il suffirait de réactiver.
- **Glisser-déposer natif : #666 fermé comme non prévu.** L’auteur signalait une limite de l’API en octobre 2025 ; cette déclaration historique ne vaut pas vérification de toutes les possibilités de l’API actuelle. La solution effectivement livrée est le clic de prise/dépôt. [Réponse](https://github.com/ClaudeMetz/FactoryPlanner/issues/666#issuecomment-3448101436).

### Attention aux changements liés aux solveurs

Les pourcentages d’étape et les limites de machines ont été retirés pour faciliter l’harmonisation des solveurs et leur configuration par étage. Les réintroduire exige une décision sur le modèle et les solveurs concernés ; ce n’est pas seulement restaurer une touche. La résolution à partir des entrées est en préparation dans la [PR #919](https://github.com/ClaudeMetz/FactoryPlanner/pull/919), dont la description indique que le travail d’interface et de liaison reste à faire. La [feuille de route #840](https://github.com/ClaudeMetz/FactoryPlanner/issues/840) distingue ces chantiers.

L’amont `master`, après 2.1.18, élargit déjà la possibilité de prioriser des ingrédients/produits et retire le blocage de création de sous-étage fondé sur l’ancien mode consommateur explicite, dans le cadre de la détermination automatique production/consommation. **Votre branche conserve ses règles précédentes sur ces deux points.** Cela ne constitue pas encore une nouvelle version officielle publiée. [Changement #911](https://github.com/ClaudeMetz/FactoryPlanner/pull/911), [source amont vérifiée](https://github.com/ClaudeMetz/FactoryPlanner/blob/adff94b6b303fc9c8448bf9db329cfeeb20fa593/modfiles/ui/main/production_handler.lua).

## 6. Catalogue des choix pour votre version

Les invocations proposées ci-dessous sont des **propositions**, pas des raccourcis déjà disponibles. La taille du changement est une appréciation qualitative de conception, pas une estimation de temps mesurée.

| ID | Choix possible | Invocation proposée | Nature / point de décision |
|---|---|---|---|
| **R1** | Rétablir le parcours des modes d’affichage | `Ctrl + ←/→`, dans les deux vues | Rétablissement ; en mode double, définir si l’on réduit à une vue ou parcourt seulement la principale |
| **R2** | Rétablir les flèches pour les étapes | Haut/bas : 1 ; `Ctrl` : 5 ; `Maj` : début/fin | Préférence « déplacements classiques » ; conserver les protections de sous-étage |
| **R3** | Rétablir les flèches pour les chaines | Même logique que R2 dans le panneau gauche | Même préférence pour garder une interaction cohérente |
| **R4** | Retrouver la suppression par clic | `Ctrl + droit` pour supprimer ; déplacer la coupe vers `Ctrl + Alt + droit` | Conflit à résoudre ensemble ; garder aussi `Suppr` et le menu |
| **R5** | Raccourci pour « ajouter une recette dessous » | `Ctrl + Alt + gauche` sur ingrédient/coproduit/carburant | Réexposer une action existante ; laisser `Ctrl + gauche` à la température |
| **R6** | Réinitialiser directement une machine | Entrée de menu et éventuellement `Ctrl + droit` sur la machine | Pas de coupe de machine actuellement ; réutiliser le comportement existant de réinitialisation |
| **R7** | Ajouter les touches copier/coller/couper | `Ctrl + C/V/X` au survol, en plus des gestes actuels | Nouveau chemin d’accès ; ne pas intercepter la saisie de texte ni les commandes hors du mod |
| **R8** | Modifier un objectif d’un simple clic | Objectifs : gauche = modifier ; `Ctrl + gauche` = ajouter la recette | Réglage local ciblé ; ne pas inverser les ingrédients des étapes |
| **R9** | Dupliquer de nouveau une chaine archivée | `Maj + gauche` / menu ; copie active | Retirer uniquement la restriction d’archive ; garder le refus des chaines invalides |
| **R10** | Voir toutes les actions dans l’infobulle | Préférence « aide détaillée » | Option désactivée par défaut pour éviter l’encombrement ; menu conservé |
| **R11** | Dupliquer une étape directement | Menu « dupliquer juste dessous » ; raccourci à choisir | Nouvelle action ; ne pas détourner le collage qui crée un sous-étage |
| **R12** | Appliquer les défauts à toute une chaine/un étage | Menu sur chaine ou Utilitaires ; choix du périmètre | Nouvelle action groupée ; traiter incompatibilités, qualités et configurations manuelles |
| **R13** | Appliquer un planificateur d’amélioration | Utilitaires : étage ou chaine | Nouvelle fonction, proche de #891 ; décider des éléments modifiés |
| **R14** | Sélectionner plusieurs étapes et agir dessus | Sélection explicite puis déplacer/copier/supprimer | Modification d’interface plus importante ; proche de #98 |
| **R15** | Retrouver limites par étape / débits directs / pourcentages | À définir après étude du modèle de contraintes | Chantier de solveur ; ne pas promettre un simple rétablissement |
| **R16** | Annuler/rétablir les modifications | Touches et menu à définir | Chantier transversal ; ne pas confondre avec l’historique de navigation |

Pour **R1**, ma proposition la plus simple est : le parcours choisit une seule vue à la fois et retire la seconde si elle était active. Une autre option est de garder la seconde et de sauter son bouton ; cela conserve le mode double mais demande une règle supplémentaire. Aucune des deux n’est imposée par ce rapport.

Pour **R4**, copier l’ancien raccourci de suppression sans déplacer la coupe changerait une opération en une autre au même geste : il faut donc choisir un ensemble cohérent, pas ajouter deux définitions concurrentes. Pour **R6**, « réinitialiser » ne doit jamais signifier « enregistrer comme défaut ».

## 7. Trois orientations possibles

| Orientation | Contenu | Compromis |
|---|---|---|
| **Retours ciblés — recommandée** | R1, R2/R3, R5 et R6 ; R10 en option | Retrouver les gestes rapides sans refondre toutes les commandes |
| Classique | Retours ciblés + R4 ; éventuellement R8/R9 | Plus proche des anciens réflexes, mais plusieurs différences avec l’amont |
| Clavier moderne | Garder les déplacements actuels ; R7, R10/R11, puis étudier R14 | Davantage de commandes au survol/sélection ; plus de travail sur les contextes et conflits |

Je commencerais par **R1, R2 + R3, R5 et R6**, avec des réglages ciblés plutôt qu’un éditeur général de raccourcis. **R12** est le prochain ajout fonctionnel qui parait le plus utile pour une chaine entière, mais son comportement doit être défini séparément. Je laisserais **R15/R16** à l’étude tant que leurs garanties sur les solveurs et l’historique ne sont pas fixées.

## 8. Fiche de décision

Vous pouvez répondre avec les IDs et vos variantes, par exemple : « R1 en mode une seule vue ; R2/R3 classiques ; R5 avec Ctrl-Alt-clic ; R6 au menu seulement ; garder la suppression actuelle ».

| Question | Votre choix |
|---|---|
| Modes d’affichage : rétablir R1 ? Quelle règle si deux vues sont actives ? | À choisir |
| Déplacements : prise/dépôt actuelle, flèches classiques, ou préférence entre les deux ? | À choisir |
| Suppression/coupe : système actuel ou couple classique proposé en R4 ? | À choisir |
| Insertion dessous et réinitialisation : menu seul ou raccourcis supplémentaires ? | À choisir |
| Copier/coller : garder les gestes, ajouter les touches, ou autre ? | À choisir |
| Produits principaux et archives : conserver ou modifier R8/R9 ? | À choisir |
| Nouvelle action sur une chaine entière : R12 ou R13 à prioriser ? | À choisir |
| Gros chantiers à étudier : R14, R15, R16 ? | À choisir |

Les choix d’actions et les choix d’invocation peuvent être séparés : rétablir une action ne vous oblige pas à récupérer son ancien raccourci.
