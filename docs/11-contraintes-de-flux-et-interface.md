# Choix explicites des flux dans Simplex

Fonctionnement implémenté dans la branche qualité ; les propositions initiales sont conservées ci-dessous avec le choix retenu. L'objectif est de permettre un besoin extérieur de cuivre rare tout en imposant un bilan nul du fer rare, sans perdre les améliorations de sélection présentes dans le fork local.

## Référence locale vérifiée

Deux contributions complémentaires sont vérifiées dans le fork local :

- **François, `79118308`** : `refresh_solver_frame`, dans `../FactoryPlanner/modfiles/ui/main/production_box.lua`, présente en priorité les objets de la dernière recette, à partir de `factory.last_recipe_items`, puis les autres candidats.
- **Scott Sullivan, `86415a68` et `31abc170`** : le moteur conserve les objets libres sélectionnés lorsque le plan devient linéairement dépendant ; l’interface distingue les objets libres impliqués et permet de les recontraindre, avant le diagnostic des recettes dépendantes. Les auteurs des deux commits sont Scott Sullivan ; François est le committer de la modification d’interface `31abc170`.

Ces principes doivent être conservés : contexte récent, accès aux autres objets, maintien des sélections lorsque le calcul ne peut plus aboutir et correction des choix depuis cet état. Simplex ne reprend pas nécessairement le même diagnostic de dépendance linéaire ; l’exigence commune est de ne jamais effacer les réglages pour masquer un problème.

La branche qualité actuelle utilise une interface différente, `modfiles/ui/main/solver_bar.lua`. Ses choix gaussiens ne conservent que le type et le nom d'objet. Simplex ferme les apports extérieurs des intermédiaires des plans qualité dans `modfiles/backend/calculation/simplex_engine.lua`. Le bas de page Simplex permet maintenant de sélectionner une politique par objet et qualité ; le Gaussien reste inchangé.

## Sémantique proposée

Chaque réglage appartient à un couple objet–qualité, dans un plan. Pour les fluides, l'identité de température existante est conservée. Le périmètre initial est le bilan extérieur du plan principal ; les échanges entre sous-étages restent internes et ne constituent pas des apports extérieurs.

| Choix | Apport extérieur | Surplus extérieur | Effet |
| --- | --- | --- | --- |
| Équilibré | Interdit | Interdit | Tout est fourni et consommé dans le plan, hors objectifs explicites. |
| Apport autorisé | Autorisé | Interdit | Le plan peut recevoir un complément ; il ne peut pas exporter d'excédent. |
| Surplus autorisé | Interdit | Autorisé | La production interne doit suffire ; un excédent peut rester. |
| Libre | Autorisé | Autorisé | Le bilan peut être un besoin ou un surplus. |

« Autorisé » ne signifie pas « imposé ». Un apport autorisé peut être nul. Les objectifs de production restent distincts : leur débit demandé n'est pas un surplus à interdire. Les choix sont des contraintes, pas des pénalités modulables que le solveur peut ignorer.

Exemple : cuivre rare = Apport autorisé, fer rare = Équilibré. Le solveur cherche une solution utilisant, si nécessaire, du cuivre extérieur, sans besoin ni surplus extérieur de fer rare. Si ce couple de contraintes est irréalisable, il faut l'annoncer, sans transformer silencieusement un objet contraint en objet libre.

Sans choix explicite, les règles actuelles restent inchangées. Le retour à la règle par défaut est distinct des quatre choix : le libellé montre sa traduction concrète, par exemple « Par défaut : surplus autorisé ». Les apports et surplus ordinaires d'objets non configurés ne deviennent pas subitement interdits.

## Deux propositions d'interface

### A — Sélection dans le bas de page existant, recommandée

La sélection reste dans le bas de page du plan, comme dans le fork local. La zone « Flux » reste accessible lorsque le calcul réussit. Le clic gauche bascule entre contraint et libre ; le clic droit ouvre le réglage de sens dans cette même zone. On conserve le contexte de production et les bilans visibles ; une nouvelle fenêtre n’est pas nécessaire.

Les objets déjà réglés restent accessibles. Les suggestions de la dernière recette ajoutée ou modifiée sont présentées en priorité, puis les autres objets. Les autres flux restent accessibles par recherche et filtres : Tous, Besoins, Surplus, Réglés. Un objet regroupe ses qualités ; chaque qualité possède son propre choix. Les identités restent stables après recalcul, même si un flux tombe à zéro ; les réglages explicites sont présentés avant les autres candidats, après la dernière recette.

Présentation indicative, sans débits inventés :

| Objet et qualité | Réglage | Bilan calculé |
| --- | --- | --- |
| Cuivre · rare | Apport autorisé | Besoin extérieur ou zéro |
| Fer · rare | Équilibré | Zéro ou diagnostic |

Les icônes utilisent les badges de qualité existants. Les libellés et infobulles expliquent les états ; la couleur ne suffit jamais à les distinguer. Un sélecteur compact propose les quatre choix, sans passage obligatoire par un cycle de clics. Le retour à la règle par défaut est accessible sur chaque ligne.

Chaque clic et changement de sens recalcule immédiatement, sans bouton de validation. La règle par défaut est rétablie depuis le réglage secondaire ; un échec conserve tous les choix. Le bilan obtenu est affiché avec son sens et son unité ; les anciens résultats ne sont pas présentés comme actuels en cas d'échec.

### B — Fenêtre dédiée de réglage des flux

Même contenu et mêmes règles, dans une fenêtre plus large, adaptée aux très grands plans. La recherche et les groupes de qualités disposent de plus de place. Le compromis est la perte de consultation directe des lignes de production pendant la sélection. Cette option reste à comparer à une maquette avant implémentation.

## Diagnostics et persistance

- Les choix restent visibles et modifiables lorsque le calcul échoue.
- Un objet absent du plan conserve son réglage, affiché comme inactif ; il n'est pas supprimé par un recalcul.
- La modification d'une qualité ne modifie pas les autres qualités du même objet.
- Les réglages doivent suivre sauvegarde, export et duplication du plan.
- Le diagnostic distingue l'impossibilité des contraintes d'un objectif de production non satisfait. Identifier exactement les contraintes responsables demande un travail de diagnostic dédié : le dernier choix modifié ne suffit pas à prouver la cause.
- Autoriser un apport ne doit pas encourager un apport et un surplus artificiels du même objet. La fonction d'optimisation et la présentation du bilan net doivent être contrôlées ensemble.

## Étapes de la conception initiale

1. Valider la sémantique des quatre choix et choisir entre les interfaces A et B.
2. Calculer sur l'export utilisateur des variantes cuivre rare libre/autorisé et fer rare équilibré, avec un état de recherche explicitement défini ; présenter les bilans réels ou l'impossibilité.
3. Produire une maquette avec ces vrais flux et les états de défaut, erreur et réglage inactif ; vérifier la lisibilité compacte.
4. Implémenter la politique par identité qualifiée puis les contrôles, en conservant les plans non configurés.
5. Vérifier dans Factorio le rendu, la conservation des choix, les sous-étages, les bilans et la persistance. Le support qualité du solveur gaussien reste un chantier séparé.

Ces choix explicites ne remplacent pas la révision de la fonction d'optimisation : ils définissent les solutions autorisées, puis Simplex choisit entre celles qui restent possibles.

## Comparaison visuelle

Deux maquettes interactives ont été produites le 13 octobre 2026 : sélection dans le bas de page existant et fenêtre dédiée superposée au plan. Elles utilisent les icônes natives et des flux d’exemple sans débits inventés. La sélection d’un objet, le changement de politique, l’annulation et la recherche ont été contrôlés dans le navigateur. Aucun calcul Factorio n’est exécuté par ces maquettes ; elles ne valident pas encore le rendu de l’interface du mod. La disposition du bas de page reste recommandée pour préserver l’usage local.

## Livraison de la première version

Le fonctionnement retenu est le bas de page à clic direct, avec une ligne secondaire sur clic droit. La conservation après échec, le bilan fer équilibré/cuivre importé, l’export, la duplication, le sous-étage proportionnel et quatre phases de sauvegarde réelle sont vérifiés. Les captures Factorio et les limites figurent dans le [bilan de livraison](12-validation-flux-simplex.md). Les maquettes précédentes comportaient une validation groupée ; elle a été retirée conformément au choix utilisateur.


## Interface finalisée en 2.2.1

Le bas de page comprend maintenant la recherche, les filtres et le bilan externe dans les unités courantes. Les contrôles directs et leur rendu ont été vérifiés dans Factorio, ainsi que la reprise des sauvegardes 2.2.0. Voir le [bilan de la version 2.2.1](13-interface-simplex-2.2.1.md) pour les captures, les vérifications et les limites.
