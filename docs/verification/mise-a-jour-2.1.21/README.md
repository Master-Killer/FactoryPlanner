# Vérification de la mise à jour officielle 2.1.21

Le [rapport d’évaluation](../../40-evaluation-officielle-2.1.21.md) explique les conclusions. Les [observations](observations.md) présentent les résultats comparés sous forme de tableau. Les journaux complets sont conservés dans [journaux](journaux/).

Les sources comparées sont épinglées dans `verifier.py` : officielle 2.1.19, commit supprimant la catégorie sous-produits, officielle 2.1.21 et notre branche `553521cb`. Les sondes construisent les vrais objets du mod puis appellent le solveur dans Factorio. Elles enregistrent neuf scénarios pour chacun des trois moteurs. Les compteurs de la sonde ne doivent pas être interprétés comme 108 assertions : c’est le tableau des valeurs observées qui établit les différences.

`reproduction.lua` importe trois fois le même [plan réel](../../reproductions/simplex-officiel-sans-qualite/plan.txt) pour chaque version finale comparée. Les autres lancements exécutent les suites officielles sans changement de leurs assertions. Les sources du mod ne sont jamais modifiées. Aucun chronométrage d’appels d’outil n’est utilisé.

Pour relancer depuis la racine du dépôt, avec un chemin de sortie qui n’existe pas encore :

```sh
export FACTORIO='/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio'
python3 -B docs/verification/mise-a-jour-2.1.21/verifier.py /private/tmp/fp-evaluation-nouvelle-execution
```

Le lanceur nécessite Python 3.12 ou ultérieur pour l’extraction filtrée des archives. Il extrait les révisions déjà disponibles dans Git et emploie la sauvegarde de test versionnée. Chaque lancement a ses propres mods, configuration et données utilisateur et utilise `--disable-audio`. Les sources, journaux et répertoires de l’exécution sont conservés à l’emplacement choisi. Il ne télécharge ni ne met à jour Factorio.

Environnement observé : Factorio 2.1.23, build 87750, mac-arm64. Neuf scénarios × trois moteurs × quatre révisions = 108 observations distinctes ; trois imports du plan réel × trois versions = neuf imports ; 35 cas officiels répartis dans cinq configurations. Les relances de contrôle ne sont pas additionnées. Ce périmètre est ciblé ; il ne constitue pas une validation de toutes les sauvegardes, de pY ou d’une future fusion.

La [liste des conflits](conflits.txt) vient d’une fusion sans commit dans un clone temporaire. La copie de travail utilisateur n’a pas été fusionnée. Les journaux conservés reflètent les lancements corrigés : catégorie et priorité correctement configurées dans les probes ; mod officiel `recycler` actif pour les suites amont conformément à leur lanceur.
