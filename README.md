![CI](https://github.com/asmaebattach4-cmyk/projet-tsp/actions/workflows/ci.yml/badge.svg)

# Projet TSP : comparaison de 3 algorithmes sur 2 jeux de données

Dans ce projet je compare trois façons de résoudre le problème du voyageur de commerce (TSP) :

- **Brute Force** (méthode exacte) : teste toutes les tournées, donne l'optimum, mais seulement jusqu'à environ 10 villes.
- **Nearest Neighbor** (heuristique) : va toujours vers la ville la plus proche. Très rapide, mais la tournée est moyenne.
- **Genetic Algorithm** (métaheuristique) : algorithme génétique, avec du hasard, donc je fais 3 exécutions et je prends la moyenne.

Les algorithmes sont écrits en **Python** (`tsp_algos.py`). **R** s'occupe de l'interface Shiny et des graphiques, et appelle Python avec `reticulate`.

## Les données

J'ai pris deux instances de la même collection (Waterloo, format TSPLIB) :

- **mo14185** : 14 185 localités du Maroc. Meilleure tournée connue : 427 377.
- **mu1979** : 1 979 localités d'Oman. Optimum prouvé : 86 891.

Je les compare sur les mêmes tailles d'échantillons (n de 5 à 1 000, points tirés au hasard avec une graine fixe), puis sur l'instance complète. Pour l'instance complète, j'utilise des versions de NN et GA sans matrice de distances, parce que la matrice 14 185 × 14 185 prendrait environ 1,6 Go.

Il y a aussi `d1655.tsp` dans `data/` si on veut remplacer Oman : il suffit de changer la ligne `ACTIFS` dans `fonctions.R`.

## Fichiers

- `app.R` : application Shiny (onglets Données, Résultats, Test interactif)
- `fonctions.R` : lecture des données, banc d'essai, tableaux et graphiques côté R
- `tsp_algos.py` : les algorithmes en Python
- `generer_banc_essai.R` : lance le banc d'essai sans Shiny et écrit le CSV
- `data/` : les fichiers `.tsp`
- `resultats/resultats_banc_essai.csv` : résultats affichés dans l'application
- `tests/`, `bench_ci.py`, `Dockerfile`, `requirements.txt`, `.github/workflows/ci.yml` : partie MLOps (voir plus bas)

## Installation et utilisation

```r
install.packages(c("shiny", "reticulate", "ggplot2"))
reticulate::py_install("numpy")
```

Ensuite, dans RStudio, ouvrir `app.R` et cliquer sur **Run App**. Sans Shiny : `Rscript generer_banc_essai.R` (environ 3 à 4 minutes).

Les temps affichés dépendent de la machine. Avant la présentation il vaut mieux relancer le banc d'essai (bouton en bas de l'onglet Résultats).

## Protocole

- Genetic Algorithm : population de 50, 100 générations, 3 exécutions par taille.
- Brute Force : seulement pour n ≤ 10. Au-delà, le temps est une estimation basée sur la croissance en (n−1)!.
- Écart par rapport à la référence : optimum donné par Brute Force pour n ≤ 10 ; pour 10 < n ≤ 1 000 je compare avec Nearest Neighbor + 2-opt (donc l'écart est indicatif) ; pour l'instance complète, valeur publiée.

## Remarques

- « 14 185 villes » est un raccourci : ce sont des localités (villes, villages, douars...).
- 427 377 n'est pas un optimum prouvé, c'est la meilleure tournée connue (borne inférieure 427 246).
- Le GA (croisement à un point, sans recherche locale) se dégrade vite quand n augmente. C'est un résultat de l'étude, pas un bug.

## MLOps

Pour que le projet soit reproductible et vérifié automatiquement, j'ai ajouté :

- des **tests** avec pytest (`tests/test_algos.py`) : tournées valides, Brute Force bien optimal, GA reproductible avec la même graine ;
- un **mini-benchmark** (`bench_ci.py`) sur les deux jeux de données avec de petits n ; il échoue si un algorithme bat l'optimum ;
- une **intégration continue** avec GitHub Actions (`.github/workflows/ci.yml`) : à chaque `git push`, les tests et le mini-benchmark sont lancés, le tableau de résultats apparaît dans l'onglet Actions et le CSV est gardé en artefact ;
- un **Dockerfile** et un `requirements.txt` pour pouvoir relancer le projet sur n'importe quelle machine.

Pour tester en local :

```bash
pip install -r requirements.txt
pytest -q
python bench_ci.py
```

## Problèmes fréquents

- `Python module tsp_algos was not found` : lancer l'application depuis le dossier du projet.
- `No module named numpy` : `reticulate::py_install("numpy")`.
- `module '...' has no attribute` : Session > Restart R, puis Run App.
