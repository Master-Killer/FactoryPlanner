# Collecte partagée et provenances par recette — 2.2.34

> Historique de la version 2.2.34. Le modèle de débits indépendants est remplacé en [2.2.35](48-plateforme-debits-asteroides.md).

La collecte utilise une seule ligne pour toutes les matières. Le choix de provenance se fait dans le sélecteur de recettes, sur les ingrédients spatiaux. Le bouton « Orbite / trajet » de l’en-tête et le contexte du dialogue de fabrique sont retirés.

## Parcours

1. Sur un fragment en inventaire, choisir **Collecter les fragments d’astéroïdes**. Cette recette récupère plusieurs matières avec les mêmes collecteurs ; leurs débits suivent les besoins indépendamment.
2. Sur un fragment flottant, choisir une provenance qui fournit déjà des fragments, ou une destruction de petits astéroïdes.
3. Sur un petit astéroïde, choisir une provenance qui contient cette taille, ou une destruction d’astéroïdes moyens. Continuer de la même façon pour les tailles supérieures.
4. Dérouler les munitions depuis les ingrédients des destructions, comme les autres chaines de fabrication.

Les recettes d’orbite utilisent l’illustration de leur lieu ; celles des trajets utilisent le propulseur du jeu. Les variantes de destruction sont regroupées sous la tourelle. Les infobulles nomment la provenance, la taille ou les munitions.

Chaque provenance fournit seulement la taille choisie et les matières effectivement présentes dans les prototypes chargés. Elle ne détruit aucun astéroïde. Les différentes tailles sont proposées uniquement lorsqu’elles apparaissent directement dans les données de l’orbite ou du trajet ; les tailles obtenues par destruction restent des recettes distinctes.

[Tableau natif](images/asteroid-workflow-2.2.34/science.jpg) · [Sélection de provenance](images/asteroid-workflow-2.2.34/picker.jpg) · [Productivité dans les utilitaires](images/asteroid-workflow-2.2.34/utilities.jpg).

## Calcul

Le solveur répartit la capacité d’un même groupe de collecteurs entre les matières. Pour le jeu officiel, un fragment flottant récupéré donne un fragment en inventaire : le nombre de collecteurs correspond au temps moyen de capture multiplié par la somme des débits réellement capturés. Les débits peuvent être différents ; aucune proportion de collecte fixe n’est imposée.

Les fragments non capturés et les astéroïdes non détruits peuvent rester dans l’espace sans cout de rejet. Par défaut, la collecte ne récupère pas des fragments supplémentaires pour éliminer artificiellement un excédent de rencontres. Les retours du broyage restent dans la chaine et réduisent la collecte nécessaire.

La reproduction du beugue utilise l’export fourni, ses machines et modules rares, le trajet Nauvis–Fulgora et une destruction de petits astéroïdes oxydés. L’ancienne version renvoyait `no_solution`. La correction élimine les transformations dont les ingrédients spatiaux n’ont aucune source dans le graphe sélectionné, y compris les matières inutilisables d’un collecteur partagé. Ces variables de valeur nécessairement nulle ne créent plus de contraintes artificielles dégénérées. Une destruction sans provenance reste à zéro et indique la source manquante ; elle ne bloque pas une collecte correctement alimentée.

Le test complet déroule ensuite les tailles moyennes et petites depuis la provenance Nauvis–Fulgora, retrouve l’objectif de 100 sciences/s et vérifie l’absence d’imports de fragments. Les débits des tourelles et des munitions sont positifs. Ce résultat n’affirme pas qu’une plateforme quelconque rencontre assez d’astéroïdes pour atteindre ce débit.

Les objectifs par nombre de collecteurs portent sur la capacité totale partagée. Les plans gaussiens utilisant cette collecte passent à Simplex ; les objectifs de capacité utilisent aussi Simplex. Une collecte à débits indépendants ne peut pas servir de recette de référence à un sous-étage proportionnel : cette action est désactivée avec une explication. Les anciennes collectes placées ainsi sont dépliées lors de la migration, sans supprimer leurs recettes. La collecte peut rester dans un sous-étage défini par une recette de production ordinaire.

## Productivité

Les bonus des broyages ordinaires et avancés sont disponibles dans les **Utilitaires**, dans le tableau existant des bonus de recherche et de productivité. La valeur actuelle vient de la force du joueur ; une valeur personnalisée s’applique à la fabrique et remplace ce bonus, sans le compter deux fois. Le test change effectivement ce réglage dans le dialogue, ferme celui-ci et vérifie la diminution du besoin de collecte tout en conservant l’objectif de science.

## Migration et installation

Les anciennes collectes globales et les trois lignes de récupération par matière sont remplacées par la collecte partagée et des provenances explicites. Les productions ordinaires, leurs qualités, leurs modules et les objectifs sont conservés. Les commentaires des anciennes lignes sont réunis sur la collecte. L’ancien contexte global est retiré après conversion.

L’archive `factoryplanner_2.2.34.zip` est installée par lien symbolique dans le dossier actif de Factorio 2.1. Le mod est activé, sans version épinglée ; 2.2.34 est la plus récente des archives présentes. Toutes les archives précédentes sont conservées.

SHA-256 : `e752beb49b86840aad721b9c8aaf220f4d8bb88b198cfc35aef140a5f21fa093`.

L’installation sur disque est vérifiée. Le jeu personnel déjà ouvert doit être **complètement quitté puis relancé** pour charger cette version ; il n’a pas été fermé automatiquement.

## Vérifications et limites

**Méthode :** instances natives Factorio 2.1.23 isolées, toujours avec `--disable-audio`. Les relances après correction ne sont pas additionnées aux cas distincts. Les captures montrent le rendu français du ZIP final, pas une maquette.

- Suite complète : **94 couples cas/configuration sur 15 configurations**, conformes. Puis les derniers ajustements de migration et de sous-étages sont revérifiés dans les contrôles spatiaux du paquet final.
- ZIP final : **13 contrôles en français et 13 en anglais**, puis **un contrôle graphique français**, conformes. Cela couvre notamment la capacité partagée avec des débits différents, les composants, l’électricité, les qualités, les objectifs par machines, le choix réel de provenance, la productivité, les recettes sans source, la migration et l’export/import.
- Persistance : **deux fabriques** créées et sauvegardées avec la vraie 2.2.33, en orbite de Nauvis et sur Nauvis–Vulcanus, puis rechargées dans un second processus avec la 2.2.34. Une collecte partagée, les provenances, les productions rares et les deux objectifs de 100 sciences/s sont vérifiés après migration et recalcul.
- Contrôles statiques : syntaxe Lua, quatre tests du constructeur d’archive, contrôle des **832 entrées françaises dans six fichiers**, conformité des paramètres et absence de clés dupliquées.

Le nombre de collecteurs reste une estimation mécanique automatique : pleine puissance, répartition uniforme dans la zone avant et cycle moyen selon la géométrie, les bras, leur vitesse et la qualité. Le chevauchement des zones, les files d’attente et les pertes ne sont pas simulés. Les provenances donnent les proportions des matières pour chaque taille sélectionnée, pas un débit absolu disponible ; la largeur, la vitesse et le temps de trajet de la plateforme ne sont pas déterminés par ces recettes. La défense reste limitée aux armes à impacts directs prises en charge. Ces limites sont distinctes du fonctionnement vérifié de la chaine de fabrication.
