# Avancement et suite du plan qualité

État vérifié le **12 octobre 2026**, sur `feature/quality`, après l’implémentation `0b5497cc` et la référence moteur de minage `916676bd`, complétée par le scénario de chaine. Ce bilan compare les critères du [plan](02-plan-qualite.md), les sources et les scénarios déclarés avec le [journal des validations](05-implementation-et-validation.md). Les vérifications de minage ont été exécutées lors de cette mise à jour.

Le cœur fonctionnel est implémenté : produire plusieurs qualités avec des modules, réutiliser les coproduits dans une autre recette et équilibrer une boucle de recyclage avec Simplex. La première livraison n’est cependant **pas encore prête à être installée dans une partie existante** : sa migration et plusieurs critères d’acceptation restent à valider.

Les douze cas de la suite `quality` sont des scénarios déclarés dans une seule configuration, chacun comprenant plusieurs assertions. Ce nombre ne mesure pas la couverture du plan. La vérification de minage compare cinq foreuses réelles, puis une chaine minage → fonderie calculée par Simplex. La dernière vérification graphique a contrôlé sept captures nouvelles et l’absence d’exception dans le journal. Aucun pourcentage global n’est attribué à des jalons de poids très différents.

## État par jalon

| Lot | État | Ce qui existe | Ce qui empêche de le clore |
| --- | --- | --- | --- |
| **A — Oracle moteur** | Socle établi, couverture partielle | Machines réelles pour les règles de produits, foreuses avec qualité/productivité, objets qui se décomposent et four avec résidu qualifié ; environnement isolé. | Déblocages progressifs, effets négatifs de qualité, chaines personnalisées et essais spécifiques de certaines étapes. Le décalage négatif de produit testé ne valide pas un effet négatif de module. |
| **B — Modèles et persistance** | Implémenté, migration à valider | Identités qualifiées, modèles, districts, sérialisation, absence ancienne interprétée comme normal, invalidation d’une qualité disparue, marqueur d’échange. | Sauvegarde/rechargement réel, passage depuis une sauvegarde officielle 2.1.18 et version de développement distincte. `info.json` annonce encore 2.1.18. |
| **C — Coefficients** | Implémenté sur le périmètre courant | Méthodes natives pour les recettes, répartition avant réduction, produits dupliqués, fluides, portions non productives et catalyseurs qualifiés. | Combinaisons supplémentaires productivité/qualité confrontées à des entités réelles ; qualités cachées, chaines disjointes et cas particuliers de mods. Le générateur exclut encore les qualités cachées autres que normal. |
| **D — Simplex et contraintes** | Cœur fonctionnel vérifié | Coproduits consommés, recyclage dissipatif, ordre des lignes, surplus séparés des objectifs, objectif impossible, refus des autres moteurs et conversion explicite. | Objectifs qualifiés définis par nombre de machines et exigences multiples ; cas numériques difficiles. Les intermédiaires produits sur place sont fermés aux importations, les besoins externes restent autorisés ; cette politique n’a pas encore de réglage utilisateur par flux. |
| **E — Étages et étapes particulières** | Partiel ; minage obligatoire vérifié | Deux dispositions de sous-étage proportionnel, bilans de district, décomposition, recherche et carburants/résidus. Minage confronté à des foreuses réelles et minerai amélioré consommé dans une chaine Simplex. | Ressources particulières de mods ; cultures et lancements ; davantage de cas d’étages désactivés/reconfigurés ; diagnostic des couplages de cycles dépassant le contrat proportionnel. Le refus des autres catégories synthétiques ne remplace pas le support du minage, qui est obligatoire. |
| **F — Interface** | Implémentée, réception à faire | Choix d’objectifs et de recettes, badges, vues principale/compacte, survol séparé, carburants et mode futur ; captures et gestionnaires GUI testés. | Parcours utilisateur complet sur des recettes vanilla et un plan représentatif ; panneau de choix natif ouvert après clic. Les composants sont natifs, mais la capture d’une machine avec badges ne prouve pas que ce panneau a été inspecté. |
| **G — Échanges et actions** | Principaux parcours implémentés | Import/export, avertissement de compatibilité, presse-papier, carburants, plans avec qualités de recette et machine distinctes, signaux de combinateurs et pipette. | Couverture complète des filtres d’inserteurs/répartiteurs, duplication de lignes/étages, API distante, changements de force/prototypes et disparition d’une qualité dans un plan complet. Le test de recherche vérifie la programmation du recalcul, pas une succession réelle de déblocages. |
| **H — Validation et livraison** | En cours | Tests ciblés, non-régression, captures réelles, contrôle des exceptions tardives et journal versionné. | Migrations réelles, critères numériques, mesures sur plusieurs tailles de plans, essai utilisateur et paquet de développement identifié. Pas de publication ni de contribution amont préparée pour livraison. |
| **I — Autres solveurs** | Différé volontairement | Diagnostic empêchant les flux qualité avec Gaussien ou séquentiel. | Leur adaptation reste hors de la première livraison, conformément au choix Simplex seul. |

## Suite recommandée

### 1. Fermer les risques du calcul courant — A, C, D et H

Avant d’ajouter de nouvelles catégories, compléter les scénarios qui peuvent donner un résultat plausible mais incorrect :

- très faible probabilité, grande demande et recyclage presque sans pertes ;
- objectif qualifié défini par nombre de machines, puis plusieurs exigences sur une même ligne ;
- déblocage réel de qualités, annulation de recherche et comparaison avec l’hypothèse future ;
- qualités cachées et chaines personnalisées, avec conservation de leurs identités.

**Critère de sortie :** bilans confrontés aux coefficients natifs et à des références algébriques, aucun flux utile perdu aux seuils, aucune contrainte écrasée silencieusement et diagnostic explicite lorsque la cible est impossible. Corriger uniquement les problèmes effectivement mis en évidence, avec commits séparés.

### 2. Sécuriser les sauvegardes — B et H

Réserver une version de développement distincte, puis tester sur des sauvegardes isolées : chargement depuis l’officielle 2.1.18, maintien du bilan normal, création d’un plan multiqualités, sauvegarde, fermeture et rechargement. Vérifier aussi une qualité de mod retirée. Les tests actuels de `pack`/`unpack` et d’échanges ne remplacent pas ce parcours.

**Critère de sortie :** les anciens plans restent normaux, les nouveaux gardent toutes leurs qualités et les références disparues deviennent invalides sans déclassement silencieux. Aucune sauvegarde personnelle n’est utilisée sans copie dédiée.

### 3. Terminer les étapes et les frontières annoncées — E

Le minage avec modules de qualité est obligatoire : sa comparaison à des foreuses réelles et la consommation du minerai amélioré ont maintenant passé. Étendre sa couverture aux ressources particulières de mods, établir les règles des cultures et lancements, puis décider explicitement leur prise en charge ou leur exclusion de la première version. Ajouter les cas de sous-étages et diagnostics encore manquants. Conserver le contrat proportionnel existant tant qu’un cas reproductible ne justifie pas une résolution globale.

**Critère de sortie :** chaque catégorie a une référence vérifiée ou une limite précise, visible dans l’interface et le document de livraison.

### 4. Faire la réception fonctionnelle et visuelle — F et G

Utiliser des recettes et modules vanilla : production normale avec amélioration, consommation des coproduits, recyclage et objectifs de plusieurs qualités. Examiner le sélecteur natif ouvert après clic, les infobulles et les actions, dans les deux vues. Vérifier les filtres, les duplications et les changements de contexte non encore couverts.

**Critère de sortie :** le parcours demandé fonctionne avec les réglages réels du jeu ; les captures rendent lisibles les besoins, surplus et impossibilités sans confondre qualité de recette et qualité de machine.

### 5. Préparer la version d’essai — H

Mesurer les calculs sur plusieurs tailles de plans, documenter les limites finales et produire une archive de développement identifiable pour un essai dans une instance séparée. Préparer ensuite une proposition amont, sans publication, envoi de message ni fusion automatique.

## Point de décision actuel

Le prochain lot recommandé est **la validation des cas limites du Simplex et des déblocages**, avant l’élargissement aux cultures/lancements. Le besoin principal fonctionne déjà dans les scénarios vérifiés ; l’effort restant porte sur sa fiabilité et la compatibilité d’une version utilisable, pas sur l’adaptation des deux autres solveurs.
