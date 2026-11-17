# Rectifications, suppression de recette et comparaison avec YAFC CE

## Ce que les nouveaux essais établissent

Méthode : Factorio natif 2.1.24, archive FP 2.2.39 inchangée, trois imports indépendants par variante. Pour la qualité, les autres technologies restent débloquées comme dans l’essai précédent, mais `epic-quality` et `legendary-quality` sont explicitement retirées. Des assertions vérifient rare accessible, épique et légendaire inaccessibles. Le mode futur de l’usine importée est désactivé. Les matrices contrôlées ne contiennent aucune qualité épique ou légendaire. Ce plafonnement reproduit la limite de qualité indiquée, pas tous les bonus et recherches de la sauvegarde personnelle.

### Contrainte conservée après suppression : souvenir confirmé

Sur le premier export, la séquence testée est : autoriser temporairement l’entrée d’engrenages, ajouter convoyeur et recette d’engrenages, remettre les engrenages en `Contraint`, supprimer le convoyeur puis la recette d’engrenages. Il ne reste alors que les fioles vertes, qui ne consomment pas directement d’engrenages.

**Trois fois sur trois**, la règle `item/iron-gear-wheel=balance` reste enregistrée, sans recette qui la référence. Le plan fonctionne à ce stade ; ajouter de nouveau un convoyeur provoque `no_solution`. C’est bien une restriction devenue orpheline qui se réactive. Les ajouts et changements de règle passent par les évènements de l’interface ; les suppressions appellent son gestionnaire réel avec l’action `delete`, sans reproduire l’appui physique sur la touche.

Témoin distinct : si le convoyeur reste présent pendant la suppression de la recette d’engrenages, l’objet demeure référencé et l’interdiction d’import reste une contrainte pertinente, quoique incompatible avec la nouvelle chaine. Ces deux cas ne devraient pas être confondus.

Preuves : [séquences et résultats](preuves/suppression-engrenage.md), [journal incluant chaque état et sa règle](preuves/suppression-engrenage.log).

### Qualité plafonnée à rare : correction du diagnostic précédent

| Variante | Premier export qualité | Dernier export qualité |
| --- | --- | --- |
| Import inchangé | Résolu 3/3 | Résolu 3/3 |
| Retrait des modules de qualité des foreuses | Résolu 3/3 | Non bornée 3/3 |
| Ajout de fonderies inhabituel + rare | Résolu 3/3 | Résolu 3/3 |
| Minerais disponibles explicitement en sortie uniquement | Résolu 3/3 | `in_progress` 3/3 |
| Projection des surplus terminaux gratuits | Résolu 3/3 | Résolu 3/3 |

`in_progress` est ici le statut retourné après cette exécution du solveur, pas la preuve d’une absence de solution. Nous n’en tirons aucune mesure de temps ni conclusion de non-terminaison.

**Je retire l’affirmation selon laquelle le premier diagnostic expliquait exactement ta capture en partie.** Il expliquait un défaut reproductible avec toutes les qualités accessibles. Avec ta limite rare, les deux exports inchangés fonctionnent dans cet environnement. La reproduction exacte du symptôme initial reste ouverte : les exports n’incluent pas l’état complet des recherches et bonus de ta force.

Il existe néanmoins encore un faux statut « non bornée » sans épique ni légendaire : dans le dernier plan, retirer uniquement les modules de qualité des foreuses suffit. Un témoin est construit à partir du même plan avant retrait : mêmes débits des autres recettes, nombre de foreuses ajusté au coefficient de minerai normal, puis imports/exports externes reconstruits. Le vérificateur contrôle **toutes les 78 égalités et 121 variables**, avec une erreur relative maximale de `4,53 × 10⁻¹⁵`. L’objectif possède une borne finie. Cela prouve une autre instabilité réelle, sans reproduire pour autant l’action initiale rapportée.

La projection des surplus ne répare pas ce dernier témoin : **elle n’est donc pas une correction suffisante du solveur**. Les résultats précédents restent des preuves limitées à leurs scénarios.

Preuves : [premier export plafonné à rare](preuves/qualite-rare-1.md), [dernier export plafonné à rare](preuves/qualite-rare-2.md), [certificat indépendant](preuves/controle-modele-rare.md).

## Comment YAFC: Community Edition traite ces situations

Analyse du code officiel au commit **5656cc8d21f1f54bbed4ad998c21d94f43ce6825**, daté du 17 novembre 2026. Code téléchargé et lu ; pas d’exécution de l’application ni de reproduction de ces exports dans YAFC. Les conclusions ci-dessous portent sur le modèle et les chemins de code vérifiés.

### Liens locaux et nettoyage

YAFC équilibre les objets liés, avec aussi certains liens implicites pour les fioles de science. Il recherche le lien dans la table courante puis chez ses parents : un lien local isole un objet ; sans lien local, un lien parent peut réunir les productions de plusieurs sous-tables dans un même calcul.

Lorsqu’un lien n’a plus aucune référence active, ni objectif non nul, ni référence dans une recette désactivée, YAFC le supprime et reconstruit son index. Si un lien manque seulement de production ou seulement de consommation, il le conserve mais relâche sa contrainte et le marque comme non satisfait. [Code du calcul et du nettoyage](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc.Model/Model/ProductionTable.cs#L538-L549).

Cette distinction répond directement à ton souvenir sur les engrenages. Pour FP, le nettoyage des règles sans référence est une bonne adaptation ; relâcher silencieusement une interdiction explicite d’import/export changerait en revanche sa signification.

### Surplus et interface

Sans lien, un produit reste dans le bilan affiché sans égalité imposant sa consommation. Un lien peut aussi autoriser la surproduction. L’interface propose explicitement de créer/supprimer un lien et d’autoriser la surproduction ; elle indique quand le lien appartient au parent. [Interface des liens](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc/Workspace/ProductionTable/ProductionTableView.cs#L1146-L1197).

Ce modèle est proche du besoin « mes minerais supérieurs restent des surplus », mais un lien YAFC n’est pas l’équivalent exact d’une permission de passage à une frontière FP.

### Qualités accessibles

La production de qualité s’arrête à `Quality.MaxAccessible`, déterminée par les étapes de progression du projet. Les qualités non accessibles ne deviennent donc pas des sous-produits implicites. [Génération des produits](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc.Model/Model/ProductionTableContent.cs#L541-L590), [limite accessible](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc.Model/Data/DataClasses.cs#L871-L885).

Dans FP, `quality.build` utilise déjà les chances natives avec la force du joueur, sauf mode futur explicite. C’est mon protocole initial qui avait débloqué les deux qualités supplémentaires ; ces essais ne démontrent pas que FP les génère à tort dans ta partie.

### Solveur et diagnostic

YAFC utilise OR-Tools/GLOP. Il distingue notamment une impossibilité de satisfaire les contraintes et une erreur numérique. Après un échec, il tente un calcul avec variables d’écart pour localiser des déséquilibres ; cela produit des avertissements de boucle ou de surproduction nécessaire. [Résolution et diagnostic](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc.Model/Model/ProductionTable.cs#L560-L653).

La configuration autorise une tolérance de faisabilité de `1e-1`. Ce choix propre à YAFC n’est pas une valeur à copier sans évaluer les erreurs de conservation dans FP. [Création du solveur](https://github.com/Yafc-CE/yafc-ce/blob/5656cc8d21f1f54bbed4ad998c21d94f43ce6825/Yafc.Model/Data/DataUtils.cs#L245-L251). Cette lecture ne prouve pas l’absence de faux diagnostics dans YAFC.

## Recommandation actualisée pour FP

1. **Nettoyer les règles devenues orphelines après suppression**, lorsque l’objet n’apparait plus dans les recettes du bloc et ses descendants, les objectifs ou les recettes désactivées. Conserver les restrictions encore pertinentes et intégrer le nettoyage à l’annulation de la suppression.
2. **Garder les choix locaux d’entrée/sortie**, avec sélection séparée de la modification, et aucune configuration globale imposée à l’utilisateur. Les liens YAFC confirment l’intérêt d’un calcul commun avec une portée locale explicite.
3. **Traiter les surplus autorisés comme des résultats sans consommation obligatoire.** La projection reste une simplification utile quand ses préconditions sont établies, pas le correctif numérique complet.
4. **Corriger et vérifier la classification du Simplex.** Ajouter ces deux témoins admissibles comme régressions, instrumenter le calcul qui retourne `unbounded`, vérifier sa direction d’amélioration et examiner une séparation de la recherche de faisabilité et de l’optimisation. Une réécriture du solveur ou une dépendance OR-Tools ne se justifie pas encore par cette seule comparaison.
5. **Compléter la reproduction du cas en partie** avec ses recherches, bonus et réglages de qualité réels avant d’annoncer sa résolution. Aucun changement du mod n’est livré par cette investigation.

## Relancer les nouveaux essais

```sh
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py --quality first --max-quality rare
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py --quality second --max-quality rare
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/verifier_modele.py docs/reproductions/flux-sous-usines-2026-11-17/preuves/modele-rare witness-plain witness-original --adjust-mining
```
