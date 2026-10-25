# Collecte automatique selon l’orbite ou le trajet — 2.2.33

> Version historique, remplacée par la [collecte partagée et les provenances par recette](47-collecte-partagee-provenances.md).

## Correction du parcours utilisateur

La 2.2.32 laissait deux problèmes dans un plan existant : les anciennes lignes ouvraient encore une demande de débit à saisir, et les nouvelles recettes dépendaient d’une ligne de source séparée dont le contexte pouvait rester vide. Les tests précédents configuraient ce contexte directement et ne prouvaient donc pas que le parcours utilisateur fonctionnait.

La correction intègre les ressources spatiales au calcul de la fabrique :

- Le choix **Orbite / trajet** est visible dans l’en-tête, à côté du titre de la fabrique. Il pilote directement les ressources disponibles.
- Aucune ligne « Apport de l’environnement » n’est à ajouter. Les anciennes lignes de ce type sont retirées au chargement.
- Les anciennes recettes globales de collecte sont converties automatiquement en recettes de récupération et, si nécessaire, de fragmentation. Leur orbite ou trajet devient le contexte de la fabrique.
- Aucun débit, distance ou taux d’utilisation n’est demandé pour les collecteurs. Leurs anciens réglages n’influencent plus le calcul.
- La récupération des fragments est accessible depuis le sélecteur de recettes habituel. Les anciennes sources n’y sont plus proposées, même avec l’affichage des recettes cachées.
- Les astéroïdes absents de l’orbite ou du trajet choisi ne peuvent pas être utilisés comme une ressource externe gratuite. Les recettes de destruction incompatibles sont signalées.
- Les astéroïdes ou fragments flottants laissés dans l’espace ne sont pas présentés comme des objets produits dans l’inventaire de la fabrique.

Pour une fabrique qui n’avait aucune orbite ni aucun trajet défini, choisir ce contexte dans l’en-tête suffit. Un ancien plan qui utilisait plusieurs contextes n’est pas attribué arbitrairement à l’un d’eux : le contexte commun doit être choisi.

## Calcul des collecteurs

Le calcul récupère la zone de capture issue des prototypes au stade des données, puis utilise la portée liée à la qualité, le décalage de la zone, la vitesse de récupération et le nombre de dispositifs de préhension.

Une intégration régulière de la zone avant fournit la distance moyenne du trajet de récupération. Le temps d’aller-retour donne une capacité théorique par collecteur. Cette estimation est entièrement automatique ; elle ne constitue pas une mesure du débit réel d’un assemblage particulier de plateforme. L’alimentation électrique complète, les trajets directs et une répartition uniforme des fragments dans la zone avant sont les hypothèses du modèle. Les captures groupées, les obstacles et la concurrence entre collecteurs ne sont pas simulés.

Le joueur configure les machines, leurs qualités et le contexte spatial. Il n’a pas à fournir le résultat du calcul à l’outil.

## Vérification sur le cas fourni

**Méthode :** import de l’export spatial fourni dans la conversation, exécution dans Factorio 2.1.23 isolé et utilisation des véritables dialogues et gestionnaires d’évènements de l’interface. Les essais graphiques chargent l’archive finale. Les relances de réparation ne sont pas additionnées aux cas distincts.

Le contrôle `testAsteroidWorkflow` vérifie :

1. L’import et la migration de l’ancienne collecte de Nauvis, avec conservation des machines rares, modules, commentaires et objectifs.
2. La production des **100 sciences spatiales/s** demandées, sans fragments externes et sans recette de source séparée.
3. La présence effective de la recette de récupération dans le sélecteur des fragments oxydés.
4. L’absence de tout champ d’estimation dans le dialogue du collecteur.
5. Le changement d’orbite vers le trajet Nauvis–Vulcanus par le bouton de l’en-tête, avec recalcul immédiat.
6. L’export/import et une migration dans un sous-étage.
7. Le fonctionnement des trois solveurs pour une nouvelle fabrique, après le seul choix d’orbite.

La suite complète couvre **93 couples cas/configuration**, répartis sur **15 configurations**, conformes. Les tests militaires utilisent un flux d’astéroïdes contrôlé pour isoler les coefficients de destruction ; ils sont distincts du contrôle du parcours utilisateur qui utilise les véritables données d’apparition de Nauvis et du trajet.

La migration est également vérifiée sur **deux fabriques** dans une véritable sauvegarde créée avec l’archive **2.2.32**, puis rechargée dans un second processus utilisant **2.2.33**. Les deux contextes, les calculs et les machines d’origine sont contrôlés après le changement effectif de version. Aucun fichier de sauvegarde personnel n’est utilisé.

L’archive finale `factoryplanner_2.2.33.zip` est identifiée par son SHA-256 :

```text
32a055123544928a5876e416e2070ca82fca17fb4e0cbb60d47a30aafa291999
```

Le ZIP exact passe **12 contrôles en français et 12 en anglais**, puis le parcours graphique en français. Les captures ont été inspectées : [tableau calculé](images/asteroid-workflow/science.jpg), [collecteur sans saisie](images/asteroid-workflow/collector.jpg), [sélecteur de fragments](images/asteroid-workflow/picker.jpg), [choix du contexte](images/asteroid-workflow/context.jpg).

L’archive est installée dans le dossier de mods personnel sous `factoryplanner_2.2.33.zip`, avec vérification de l’empreinte et du mod activé. Les anciennes archives sont conservées. Un redémarrage complet de Factorio est nécessaire pour la charger ; la session personnelle en cours n’a pas été fermée.

## Portée du calcul

La défense et la récupération nécessaires à la production sont calculées avec les armes directes prises en charge. Le flux absolu des rencontres, la défense contre tous les astéroïdes inutilisés et la durée interplanétaire restent hors de cette correction. La demande de poussée demeure un objectif explicite de la fabrique.
