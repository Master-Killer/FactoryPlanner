# Planification de la qualité

- [Fusion officielle 2.1.22 et validation — 2.2.38](51-fusion-officielle-2.1.22.md)

- [Blocs à sorties ajustables : utilisation, implémentation et validation — 2.2.37](50-blocs-ajustables-implementation.md)

- [Plan : blocs à plusieurs sorties et frontières configurables — 1 novembre 2026](49-plan-blocs-multisorties.md)

- [Mise à jour 2.1.21 : explications et vérification des chaines fournies — 25 octobre 2026](41-verification-chaines-officielle-2.1.21.md)

- [Évaluation officielle 2.1.21 : sous-produits, compatibilité et intégration — 25 octobre 2026](40-evaluation-officielle-2.1.21.md)

- [État des issues et PR : UX, solveurs et modélisation du jeu officiel — 16 octobre 2026](36-etat-ux-solveurs-et-modelisation-vanilla.md)

Documents de travail établis le **12 octobre 2026**, à partir de Factory Planner **2.1.18** et des sources publiques disponibles à cette date.

- [Analyse du code, des API et des travaux existants](01-analyse-qualite.md)
- [Plan d’implémentation et critères de validation](02-plan-qualite.md)
- [Apports de sw-rates et choix du premier solveur](03-sw-rates-et-choix-du-solveur.md)
- [Qualité dans Helmod, YAFC CE, Foreman2, FactorioLab et Upcycle](04-autres-solveurs-qualite.md)
- [Implémentation et résultats de validation](05-implementation-et-validation.md)
- [Avancement par jalon et prochaines étapes](06-avancement-et-suite.md)
- [Lot H : sauvegardes, mesures et préparation de livraison](08-validation-et-livraison.md)
- [Brouillon local pour une discussion amont](09-proposition-amont.md)
- [Mesures de résolution et de construction des vues](10-mesures-performance.md)
- [Choix explicites des flux et propositions d’interface](11-contraintes-de-flux-et-interface.md)
- [Validation et livraison des choix de flux Simplex](12-validation-flux-simplex.md)
- [Interface Simplex terminée et livraison 2.2.1](13-interface-simplex-2.2.1.md)
- [Items du bas de page et diagnostic des carburants — 2.2.3](14-items-et-carburants-2.2.3.md)
- [Qualité des lignes de consommation — 2.2.4](15-qualite-consommation-2.2.4.md)
- [Sélecteur de produits et recherche de qualité — 2.2.12](24-selecteur-produits-qualite-2.2.12.md)
- [Fours et carburants qualifiés dans les sous-étages](29-fours-et-carburants-qualifies.md)
- [Sélecteurs des machines sans amélioration de qualité — 2.2.17](30-selecteurs-machines-2.2.17.md)
- [Fusion officielle 2.1.19 et validation — 2.2.18](31-fusion-officielle-2.1.19.md)
- [Accès aux contrôles des flux — 2.2.19](32-controles-des-flux-2.2.19.md)
- [Quantités totales et fabrication des composants — 2.2.26](38-quantites-totales-et-composants.md)
- [Sélecteur de technologies : analyse et plan d’implémentation](25-selecteur-technologies-plan.md)
- [Sélecteur de technologies, conversion et validation — 2.2.14](26-selecteur-technologies-2.2.14.md)
- [Vitesse et arbre des technologies — 2.2.16](28-vitesse-et-arbre-des-technologies-2.2.16.md)

Le besoin couvert est le calcul de chaines où des modules de qualité peuvent produire des sorties de plusieurs qualités à chaque étape compatible, et où ces sorties peuvent être réutilisées pour équilibrer la production. Un affichage informatif seul ne suffit pas.

Le périmètre initial proposé est **Simplex seul pour les flux de qualité**, conformément à la possibilité acceptée par l’utilisateur. Les modèles et le calcul de coefficients restent communs ; Gaussien et séquentiel conservent leur fonctionnement existant sur les plans ordinaires et recevront la qualité dans une étape ultérieure. Un plan qualité utilisant un moteur non pris en charge doit présenter un diagnostic explicite.

La copie dédiée est `/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality`, sur la branche `feature/quality`, créée depuis `v2.1.18` (`f4cc3fea9fd6badd1b073214bc7d0ba7a0723461`). `origin` reste le fork personnel `Master-Killer/FactoryPlanner` ; `upstream` désigne `ClaudeMetz/FactoryPlanner`. Les branches de référence `reference/implement_quality` et `reference/matrix_simple_free_items` ont été téléchargées pour examen uniquement, sans fusion.

La conception est suivie d’une implémentation progressive sur cette branche. Les règles natives, modèles, calculs Simplex, interactions et captures graphiques déjà vérifiés sont consignés dans le [journal de validation](05-implementation-et-validation.md), avec leurs limites. L’archive d’essai est reliée au dossier des mods Factorio 2.1 par le lien symbolique demandé par l’utilisateur ; aucune publication n’est effectuée.

- [Alignement des bonus de recherche — 2.2.20](33-alignement-bonus-recherche-2.2.20.md)
- [Post mortem : blocage de la traduction française et contrôles proposés](34-post-mortem-locales-francaises.md)

- [Minage du tungstène : faux diagnostic Simplex — 2.2.22](35-minage-tungstene-2.2.22.md)

- [Raccourci des technologies — 2.2.28](39-raccourci-technologies-2.2.28.md)
