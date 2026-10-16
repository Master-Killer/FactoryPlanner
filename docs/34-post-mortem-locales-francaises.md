# Post mortem — blocage de Factory Planner en français

Établi le **16 octobre 2026**. Les heures de la chronologie sont celles de Paris.

**Le défaut a été introduit par une édition automatisée de l’agent le 13 octobre, lors du rétablissement des débits par heure.** Le script a ajouté `fp.unit_hour` et `fp.hour` dans les traductions anglaise et française en supposant qu’elles avaient les mêmes clés manquantes. Les clés existaient déjà en français. Les tests fonctionnels ne chargeaient pas ce fichier du sous-module `locale/`, et la fabrication des archives ne vérifiait pas les doublons. Le passage du jeu en français a rendu ce défaut bloquant.

La suppression des doublons est livrée en **2.2.21**. Les mesures de prévention proposées ci-dessous ne sont pas encore implémentées.

## Méthode et périmètre

L’enquête croise les différences et annotations Git du sous-module, les références enregistrées par le dépôt principal, le contenu français de **22 archives locales distinctes**, de 2.2.0 à 2.2.21, les scripts de test et de fabrication, et les traces ciblées des sessions d’introduction et de livraison.

Pour les sessions, les preuves d’exécution retenues sont les commandes terminées dans les enregistrements `event_msg/item_completed`, identifiées par leur identifiant d’exécution. Les copies de ces commandes dans le contexte des agents et les comptes rendus ne sont pas considérés comme des exécutions supplémentaires. Cette sélection sert à établir la chaine causale ; elle ne mesure pas la fréquence des erreurs de l’ensemble des agents.

La comparaison native réalisée pour ce post mortem comporte **deux créations de carte** avec la même archive 2.2.20 et Factorio 2.1.22 : une avec `locale=en`, une avec `locale=fr`. Chaque exécution utilise un répertoire de données et une configuration distincts, avec les mêmes mods activés : `base` et `factoryplanner`. Les vérifications de la correction comprennent aussi une création de carte et un chargement de sauvegarde en français avec la 2.2.21. Aucune sauvegarde personnelle n’est utilisée.

## Chronologie vérifiée

| Date et heure | Fait établi | Preuve |
| --- | --- | --- |
| 24 avril 2025 | La traduction française contient déjà une occurrence de `unit_hour=h` et de `hour=heure`. | Sous-module, commit `7b60af5` et annotation Git. |
| 13 octobre 2026, 19 h 48 | L’agent cherche les clés seconde/minute et l’infobulle dans le fichier français, sans rechercher les clés de l’heure. | Trace T1, ligne 348. |
| 13 octobre, 19 h 49 | Un même script ajoute les deux clés de l’heure aux fichiers anglais et français, sans condition de présence. | Trace T1, ligne 363, exécution `exec-ac583ab4-b7d5-4abd-b111-b9ed80335d06`. |
| 13 octobre, 19 h 54 | Les doublons sont commités dans `locale` par `fe517d7`, « Traduit le retour des débits par heure ». | Différence Git et trace T1, ligne 498. |
| 13 octobre, 19 h 54–19 h 55 | Les suites passent sur une copie des sources de test ; le dépôt principal référence le sous-module défectueux dans `c2755986`. | Trace T1, lignes 507 et 523. |
| 13 octobre, 19 h 55 | La 2.2.9 est fabriquée avec ce fichier français et enregistrée par `17948b6b`. | Trace T1, ligne 531, et archive conservée. |
| Livraisons suivantes | Le même défaut reste présent jusqu’à la 2.2.20 incluse. | Inspection exhaustive des archives locales. |
| 16 octobre, vers 12 h 51 | Le démarrage de la 2.2.20 en français échoue sur `Duplicate key "unit_hour" … ROOT.fp`. | Journal consulté pendant le diagnostic ; reproduction conservée. |
| 16 octobre, 12 h 55 | `f65f4c1` supprime les deux lignes en double ; `90252d18` référence la correction et livre la 2.2.21. | Commits, archive et contrôles de chargement. |

## Comment l’édition a créé le défaut

La recherche préparatoire dans le français était :

```sh
rg -n '^second=|^minute=|^unit_second=|^unit_minute=|^timescale_tt=' locale/fr/config.cfg
```

Elle permettait de trouver les emplacements d’insertion, mais ne répondait pas à la question « les clés que je veux ajouter existent-elles déjà ? ». La recherche plus large précédente sur `unit_hour` et `hour=` portait sur `modfiles` et `tests/suites`, sans le répertoire racine `locale/`.

Le script suivant traitait ensuite l’anglais et le français dans la même boucle. Il repérait `unit_minute` et `minute`, puis insérait immédiatement après ces lignes :

```python
lines[i+1:i+1] = [b'unit_hour=h']
lines[i+1:i+1] = [('hour='+hour).encode()]
```

Les clés de l’heure étaient absentes du fichier anglais à ce moment-là, mais déjà présentes dans le français. L’insertion était donc nécessaire pour l’anglais et incorrecte pour le français. Le script n’avait aucune vérification du nombre d’occurrences avant ou après modification.

La différence du commit `fe517d7` montre directement le résultat :

```diff
 unit_minute=m
 unit_hour=h
+unit_hour=h
 second=seconde
 minute=minute
 hour=heure
+hour=heure
```

Les deux nouvelles lignes sont attribuées à ce commit ; les occurrences précédentes remontent à `7b60af5`. La trace d’exécution attribue l’édition à l’assistant de la session T1. L’identité inscrite comme auteur Git est celle configurée dans le dépôt et ne permet pas, à elle seule, d’attribuer cette action à une personne.

Le scénario causal est donc établi par une commande et une différence précises. Les traces ne montrent pas de modification concurrente de ces lignes pendant l’insertion. Le maintien du sous-module en `detached HEAD` n’est pas intervenu dans cette édition.

## Pourquoi les contrôles ont laissé passer le défaut

| Contrôle observé | Ce qu’il vérifiait | Lacune concernant cet incident |
| --- | --- | --- |
| Recherche préalable | Emplacements seconde/minute et code des périodes. | Les clés françaises à ajouter étaient exclues de la recherche. |
| `luac -p` | Syntaxe des fichiers Lua. | Le fichier de traduction `.cfg` n’était pas analysé. |
| `git diff --check`, y compris dans `locale` | Erreurs d’espacement dans les différences. | Aucune vérification de l’unicité des clés. |
| Consultation des statistiques Git | Nombre de lignes et de fichiers modifiés. | La lecture de la différence française complète n’apparait pas dans la séquence de validation avant commit. |
| Suites fonctionnelles et captures | Comportement des boutons, synchronisation, calculs et disposition. | Le montage de test copiait `modfiles/` ; le fichier défectueux `locale/fr/config.cfg` était ajouté séparément seulement lors de la fabrication du paquet. |
| `package.py` | Intégrité ZIP, version interne, exclusion du mod de test et conservation des versions existantes. | Aucun contrôle syntaxique ou sémantique des locales. |
| Comparaison paquet/sources | Identité des octets archivés avec ceux du dépôt. | Le fichier source défectueux était fidèlement distribué. |
| Chargement natif ultérieur de la 2.2.17 | Chargement réel de l’archive. | Sa configuration de test ne fixait pas `locale=fr` ; ce contrôle ne prouvait pas le chargement français. |

La différence entre montage de test et paquet livré est visible dans les sources : [tests/run.sh:121](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/tests/run.sh:121) copie `modfiles`, tandis que [package.py:43](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/tests/validation/package.py:43) ajoute les `config.cfg` du sous-module. Cette différence existait déjà au commit `c2755986`.

Les tests observés ont réellement tourné et ont détecté d’autres erreurs du scénario avant leurs corrections. Le problème est leur périmètre. La documentation de la 2.2.9 annonçait les unités disponibles en français sans disposer d’une preuve de chargement du fichier français livré.

La livraison de la 2.2.20 suit encore ce schéma : suites sur les sources, génération du paquet, puis contrôle de l’archive, des sources, du lien et de l’activation. Les traces T3 ne montrent pas de lancement de cette archive avec une langue française imposée avant sa livraison.

La session T4 est un contrôle automatique d’autorisation des outils. Ses décisions portent sur le périmètre et les effets des commandes : lancement graphique isolé, absence d’accès aux sauvegardes personnelles, création du lien versionné. Ces décisions n’apportent aucune preuve de validité des traductions et ne doivent pas être comptées comme une revue fonctionnelle.

## Étendue et reproduction

Méthode de comptage : chaque archive de `.git/quality-validation/artifacts/factoryplanner_*.zip` est inspectée une fois, par version. Dans son fichier français, les occurrences sont comptées par couple section/clé. Ce corpus est exhaustif pour les archives locales conservées, sans prétendre couvrir d’autres installations ou des publications distantes.

| Archives locales | Nombre d’archives | Occurrences de `fp.unit_hour` | Occurrences de `fp.hour` |
| --- | ---: | ---: | ---: |
| 2.2.0 à 2.2.8 | 9 | 1 par archive | 1 par archive |
| 2.2.9 à 2.2.20 | 12 | 2 par archive | 2 par archive |
| 2.2.21 | 1 | 1 | 1 |

Aucun autre doublon n’a été trouvé dans les fichiers français de ce corpus.

| Vérification native | Résultat |
| --- | --- |
| 2.2.20, création de carte, `locale=en` | Réussite, code de sortie 0. |
| Même archive, création de carte, `locale=fr` | Échec, code de sortie 1, doublon `unit_hour` explicitement signalé. |
| 2.2.21, création de carte en français | Réussite. |
| 2.2.21, chargement de la sauvegarde de test avec un joueur, en français | Réussite. |

Le défaut bloque le chargement du mod lorsque cette locale est sélectionnée. L’enquête n’établit aucune perte de sauvegarde. La seconde clé dupliquée, `hour`, est prouvée par le contenu des fichiers ; le premier message d’erreur du moteur concerne `unit_hour`.

## Directives de contrôle à ajouter

**Oui, des directives ciblées sont justifiées.** Elles doivent couvrir la lecture des fichiers, les sous-modules et la portée des preuves de validation. Leur emplacement proposé est un `AGENTS.md` propre à Factory Planner, avec un rappel dans la procédure de livraison. Elles restent des propositions dans ce rapport.

1. **Vérifier chaque fichier avant d’ajouter une clé.** Lire la section concernée et rechercher les clés exactes dans chaque traduction visée, y compris les sous-modules. Une clé à ajouter doit être absente ; une clé à modifier doit avoir une occurrence unique. Interrompre l’édition si cette précondition n’est pas satisfaite. Ne pas supposer que les traductions ont les mêmes clés que l’anglais.
2. **Examiner les différences des sous-modules.** Avant commit, lire les différences complètes des fichiers modifiés dans chaque sous-module, puis celles qui sont indexées. Les statistiques du dépôt parent et le changement de référence du sous-module ne suffisent pas à examiner son contenu.
3. **Valider les données livrées.** Toute modification des locales doit être suivie d’un contrôle des clés de tous les fichiers de traduction inclus dans le paquet et d’un chargement de l’archive finale avec les langues modifiées explicitement configurées. Pour ce projet, inclure l’anglais et le français dans le contrôle minimal de livraison.
4. **Qualifier les résultats annoncés.** Préciser si le test a chargé une copie de `modfiles/` ou l’archive finale, et quelles langues il a utilisées. Une archive ZIP intègre ou identique aux sources ne prouve pas que Factorio peut la charger. Les validations d’autorisation des outils ne sont pas des validations fonctionnelles.

## Protections automatisées recommandées

Les consignes seules peuvent être oubliées. Le plus petit ensemble de protections utiles est le suivant :

| Priorité | Action proposée | Critère de réussite |
| --- | --- | --- |
| P1 | Faire échouer la fabrication du paquet en cas de clé répétée dans une même section d’un même fichier de locale. Signaler le fichier, la section, la clé et les deux lignes. | Les fichiers défectueux de la 2.2.20 sont refusés ; les fichiers corrigés sont acceptés. Le contrôle s’exécute avant la publication de l’archive. |
| P1 | Ajouter un test de chargement du ZIP final avec une configuration isolée fixant successivement `locale=en` et `locale=fr`. | La 2.2.20 passe en anglais et échoue en français ; la version corrigée passe dans les deux langues. Un échec bloque la livraison. |
| P2 | Inclure les traductions du sous-module dans les montages de tests qui prétendent couvrir le paquet complet. | Un doublon volontaire dans le français est détecté par ce parcours. |

Le contrôle statique doit porter sur le couple section/clé **à l’intérieur d’un fichier**. Une règle plus large entre plusieurs fichiers demanderait une vérification distincte des règles de fusion de Factorio. Il n’est pas nécessaire de concevoir un nouvel outil de gestion des traductions pour traiter cet incident.

La correction 2.2.21 est vérifiée, mais aucun de ces contrôles bloquants n’a été ajouté pendant le correctif. Le risque de réintroduction reste donc présent tant que ces actions ne sont pas appliquées.

## Preuves et limites

Les sessions ci-dessous sont consultées pour leurs actions pertinentes, sans présenter leurs copies de contexte comme des actions d’autres agents :

- **T1 — introduction et livraison 2.2.9**, session principale `01a135bf-0b92-7d02-9440-8dae71dd0203` : [recherche, ligne 348](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:348), [édition, ligne 363](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:363), [commit du français, ligne 498](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:498), [suites, ligne 507](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:507), [fabrication, ligne 531](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:531), [comparaison paquet/sources, ligne 543](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T16-51-15-01a135bf-0b92-7d02-9440-8dae71dd0203.jsonl:543).
- **T2 — chargement d’archive 2.2.17**, session principale `01a1316a-a313-7222-963b-21f886291413` : [configuration sans langue française imposée, ligne 5503](/Users/francoisdevemy/.codex/sessions/2026/10/12/rollout-2026-10-12T20-40-34-01a1316a-a313-7222-963b-21f886291413.jsonl:5503).
- **T3 — livraison 2.2.20**, session principale `01a136c5-ccff-7a03-ad06-90c3f0c95de5` : [suites, ligne 1333](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T21-38-15-01a136c5-ccff-7a03-ad06-90c3f0c95de5.jsonl:1333), [fabrication, ligne 1349](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T21-38-15-01a136c5-ccff-7a03-ad06-90c3f0c95de5.jsonl:1349), [vérification de l’installation, ligne 1364](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T21-38-15-01a136c5-ccff-7a03-ad06-90c3f0c95de5.jsonl:1364).
- **T4 — autorisation automatique des outils**, session `guardian` `01a135c7-b5ac-7d52-9caf-78230f01099b` : [motif du lancement graphique, ligne 69](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T17-00-43-01a135c7-b5ac-7d52-9caf-78230f01099b.jsonl:69), [motif d’installation, ligne 91](/Users/francoisdevemy/.codex/sessions/2026/10/13/rollout-2026-10-13T17-00-43-01a135c7-b5ac-7d52-9caf-78230f01099b.jsonl:91).

Journaux natifs de la comparaison : [anglais 2.2.20](/private/tmp/fp-postmortem-locale-fic8wvdn/2.2.20-en/run.log), [français 2.2.20](/private/tmp/fp-postmortem-locale-fic8wvdn/2.2.20-fr/run.log). La [validation du correctif](/Users/francoisdevemy/PycharmProjects/py/FactoryPlanner-quality/.git/quality-validation/french-locale-2.2.21/validation.md) et ses journaux sont conservés dans les artefacts locaux du dépôt.

Une tentative de création de carte avec la 2.2.9 anglaise sous Factorio 2.1.22 a rencontré une incompatibilité distincte de l’ancienne version avec `LuaFluidBoxPrototype.minimum_temperature`, après le chargement des locales. Elle n’est pas comptée comme une validation réussie. La comparaison native est donc conduite sur la 2.2.20, compatible avec le moteur disponible. L’étendue 2.2.9–2.2.20 est établie par inspection des archives ; le fonctionnement de chaque ancienne version avec son moteur d’origine n’a pas été rejoué.

Les liens vers `/private/tmp`, les sessions et `.git` désignent des preuves locales, susceptibles de ne pas être conservées sur une autre machine. Les commits et les explications ci-dessus permettent de retrouver la cause sans dépendre des seuls journaux temporaires.
