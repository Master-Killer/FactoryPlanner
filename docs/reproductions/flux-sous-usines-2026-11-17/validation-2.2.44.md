# Science verte et notes de version en 2.2.44

Chaque version est testée dans Factorio natif, avec trois imports indépendants du dernier export. Le scénario retire les recettes auxiliaires du bloc de science verte, puis ajoute le convoyeur, le bras et les engrenages avec les contrôles de production. Les nombres de machines sont vérifiés après chaque ajout. Les recherches de l’instance de test peuvent différer de la sauvegarde personnelle.

| Étape | 2.2.42 | 2.2.44 |
| --- | --- | --- |
| Ajout du convoyeur | Convoyeur actif | Convoyeur actif |
| Ajout du bras | Convoyeur et bras à zéro, objectif global atteint | Convoyeur et bras actifs, engrenages importés par le bloc |
| Ajout des engrenages | Trois recettes actives | Trois recettes actives, engrenages fabriqués sur place |

La règle « Aucun échange » du bloc moteurs est conservée. En 2.2.44, elle s’applique au bloc Simplex indépendant sans rendre les autres recettes ajustables en commun. Le test des circuits couvre aussi un plan avec une autre règle locale active. Le produit secondaire devient disponible au bloc voisin quand sa sortie est explicitement autorisée.

Le journal du jeu signalait l’absence du séparateur avant la 2.1.22 dans le ZIP 2.2.42. Le séparateur est rétabli dans le ZIP final et le contrôle d’empaquetage rejette cette erreur dans l’historique. La méthode d’écriture et de vérification est enregistrée dans [CLAUDE.md](../../../CLAUDE.md).

```sh
python3 -B docs/reproductions/flux-sous-usines-2026-11-17/reproduire.py \
  --plan docs/reproductions/flux-sous-usines-2026-11-17/plan-science-verte.txt \
  --archive .git/quality-validation/artifacts/factoryplanner_2.2.44.zip
```
