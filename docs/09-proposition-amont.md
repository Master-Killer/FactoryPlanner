# Discussion à préparer avec le mainteneur

Ce texte est un brouillon local. Aucun message Discord, ticket ou PR n’a été envoyé. Le README amont demande une discussion préalable ; l’utilisateur conserve la décision de prise de contact et de publication.

## Proposition de message

Je travaille sur mon fork de Factory Planner, à partir de 2.1.18, pour planifier les flux de qualité avec Simplex : placer des modules qualité, réutiliser leurs coproduits dans d’autres recettes et équilibrer le recyclage. Le minage avec modules de qualité fait partie du périmètre obligatoire.

La branche conserve les prototypes partagés et porte la qualité sur les références d’objets et les recettes configurées. Elle utilise les méthodes natives de Factorio 2.1 pour les coefficients des recettes et les probabilités, puis construit les bilans par qualité avant leur réduction. Les autres solveurs gardent leurs plans ordinaires ; un plan qualité exige Simplex sur tous ses étages et propose une conversion explicite.

Les travaux publics de `vapopescu`, ainsi que sw-rates et les autres calculateurs examinés, ont servi de références de conception. La branche ne fusionne pas leurs anciens moteurs ni leurs migrations expérimentales. Les décisions et comparaisons sont documentées ; les reprises exactes de code, si elles deviennent nécessaires, devront conserver leur attribution.

Des oracles avec machines réelles vérifient les règles de produits, le minage, la décomposition et les résidus de carburants. Les tests couvrent aussi les chaines, le recyclage, les transferts proportionnels, les actions GUI, la migration depuis l’officielle et le rechargement de sauvegardes qualifiées. L’archive 2.2.0 est une version de développement du fork, pas une version officielle proposée à publication immédiate.

Avant de préparer une contribution, je voudrais convenir du périmètre, de la présentation des qualités et de la compatibilité du format avec les travaux en cours. Les cultures/lancements, les règles particulières de mods, les exigences multiples de machines et la réception complète de l’interface restent à clore avant une annonce de support général.

## Points à arbitrer

- Compatibilité avec les travaux d’interface et les configurations Simplex en cours.
- Politique des intermédiaires : ils sont fermés aux imports lorsqu’ils sont produits dans le plan ; les besoins externes restent autorisés et les surplus visibles.
- Sous-étages proportionnels conservés ; aucun solveur global de cycles répartis n’est introduit.
- Format `quality_schema=1`, version de développement et avertissement sur l’import dans les anciennes versions.
- Découpage de la contribution autour des modèles, coefficients, Simplex, interactions et validations, en conservant les commits de chaque lot.
