# Contrôle des traductions françaises — 2.2.23

Méthode : contrôle exhaustif des **483 entrées** des **deux fichiers français livrés**, `locale/fr/config.cfg` et `modfiles/locale/fr/window-height.cfg`. Chaque entrée est examinée une seule fois : équilibre et imbrication des balises de police et de couleur, crochets, couleurs hexadécimales, unicité des clés et correspondance des indices de paramètres avec les entrées anglaises existantes. Les paramètres modifiés sont également comparés aux appels Lua qui les fournissent. Ce contrôle technique ne constitue pas une révision linguistique complète ni une traduction des clés encore absentes du français.

## Corrections

| Clé | Défaut corrigé |
| --- | --- |
| `shift_to_paste` | Crochet manquant dans `[/color]`, rendant les balises visibles dans l’infobulle. |
| `add_module` | Ancienne clé `add_machine_module` inutilisée, provoquant le repli anglais. |
| `throughput` | Paramètres de convoyeurs et de pompes décalés ; empilement et qualité absents. |
| `wagons_per_timescale` | Paramètres du wagon-citerne décalés ; qualités absentes. |
| `rockets_per_timescale` | Configuration et qualité du silo absentes. |
| `choose_unrestricted_items` | Nombre et nom des objets à choisir absents. |
| `solver_choice_tt` | Niveau ou usine ignoré ; description ancienne remplacée. |
| `error_no_compatible_machine` | Nom de la recette ignoré. |

## Vérification

Le script `python3 -B tests/validation/french_locales.py` passe sur les sources corrigées. Exécuté sur une copie du français précédent, il détecte la balise défectueuse, les six différences de paramètres et la clé de module manquante. Aucun doublon de clé ni autre déséquilibre de balises ou de crochets n’a été trouvé dans les fichiers français.

L’archive finale **2.2.23** est produite par `tests/validation/package.py`. Son intégrité ZIP, sa version et l’identité exacte de ses deux fichiers français avec les sources sont vérifiées.

Sous **Factorio 2.1.22**, deux instances temporaires distinctes chargent cette même archive, avec `locale=fr` puis `locale=en`. Pour chaque langue, création d’une carte et chargement de cette carte pendant un tick de benchmark : réussis. Aucune sauvegarde personnelle n’est utilisée. Journaux : `/private/tmp/fp-fr-2.2.23-ttwyf611/{fr,en}/{create,runtime}.log`.

SHA-256 : `603c6a61a8640faac8491c825f2e18081f957652dfc4913ad5188679aa12c170`.

## Installation et limites

Le lien versionné `factoryplanner_2.2.23.zip` est ajouté au dossier des mods de l’installation Factorio 2.1. Les versions précédentes sont conservées et `factoryplanner` reste activé.

La session personnelle doit être quittée complètement puis relancée pour charger cette archive. Le rendu visuel des infobulles après correction n’a pas été observé dans cette session ; les preuves couvrent les données livrées, les paramètres et le chargement natif.
