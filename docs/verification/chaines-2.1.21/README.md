# Reproduction des comparaisons sur les chaines fournies

Le [rapport](../../41-verification-chaines-officielle-2.1.21.md) explique les conclusions et les limites. Les [observations détaillées](observations.md) donnent les résultats comparés en Markdown. Les exports originaux conservés sont dans `exports/` ; les journaux natifs sont dans `journaux/`.

La référence du fork est épinglée à `553521cb5ee6e1eedc9f04ed5f14157a4c07a7ca`. Les moteurs officiels proviennent de `ca6e3f15e355c136ec5bb0f9b5c7c8bdfb2dacbd`.

Pour reproduire depuis la racine du dépôt, avec un dossier de sortie inexistant :

```sh
export FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio'
python3 -B docs/verification/chaines-2.1.21/verifier.py /private/tmp/fp-comparaison-chaines-nouvelle
```

Python 3.12 ou ultérieur est nécessaire pour l’extraction filtrée des archives Git. Le script ne télécharge et ne met à jour aucun logiciel. Chaque processus possède ses propres mods, configuration et données utilisateur. Tous les lancements utilisent `--disable-audio` et la sauvegarde de test versionnée.

Le script exécute les deux profils de recherche et les deux variantes de calcul. Chaque processus importe trois fois les neuf exports distincts et les trois variantes de diagnostic : 36 observations par processus, 144 au total. Deux anciens exports sont invalides dès la référence actuelle et ne sont pas des comparaisons de calcul réussies.

L’état `solved` ne suffit pas à conclure : les observations incluent aussi les quantités des objectifs, les entrées, surplus, débits de fabrication et nombres de machines par ligne. Les résultats livrés ont été contrôlés pour leur répétabilité et pour la satisfaction effective des objectifs sur les plans valides. La comparaison utilise une tolérance relative de 10⁻⁶ et absolue de 10⁻⁸.

## Adaptations expérimentales exactes

- La variante actuelle conserve les sources du fork sans modification.
- Dans la variante amont adaptée, la condition d’importation implicite des intermédiaires dans Simplex est élargie selon la 2.1.21. Nos contraintes explicites, coefficients de qualité, fonction objectif et correctifs numériques restent en place.
- Gaussien et séquentiel sont remplacés par les fichiers officiels. Un adaptateur fournit les objectifs de sortie selon leur nouveau contrat de données et une liste vide d’objectifs d’entrée. Aucun export testé n’en définit.
- Le modèle de données, l’importeur et la restitution des résultats restent ceux du fork. Cette expérience ne valide donc pas encore une migration ou une fusion complète de l’interface officielle.

Les variantes de diagnostic changent une seule intention à la fois : utiliser Simplex sur le nouveau plan électromagnétique ; compléter le recyclage de l’ancien plan selon le diagnostic historique ; ou imposer un bilan externe nul aux accumulateurs de l’ancien plan. Les exports originaux restent inchangés.

Les plans électromagnétiques sont placés sur Fulgora et le plan métallurgique sur Vulcanus. Un essai préparatoire incorrect sur Nauvis a été exclu des résultats conservés. Les recherches et bonus de la partie personnelle ne sont pas reconstruits à partir d’un export d’usine seul.
