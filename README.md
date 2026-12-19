# Projet TSP : Brute Force, Nearest Neighbor, Genetic Algorithm sur 2 jeux de données

![CI](https://github.com/asmaebattach4-cmyk/projet-tsp/actions/workflows/ci.yml/badge.svg)

**R** affiche (Shiny, ggplot2), **Python** calcule (reticulate).
Les 3 algorithmes (un par famille) sont appliqués au même protocole sur deux jeux de données, puis comparés.

| Famille | Algorithme | Rôle |
|---|---|---|
| Méthode exacte | Brute Force | optimum garanti, mais seulement pour n ≤ 10 |
| Heuristique | Nearest Neighbor | très rapide, qualité moyenne |
| Métaheuristique | Genetic Algorithm | aléatoire (3 exécutions, moyenne) |

## Les deux jeux de données

Deux instances de la même collection (Waterloo, « National TSPs », format TSPLIB), construites de la même façon à partir de lieux réels : même nature, tailles différentes.

| | Dataset 1 : **mo14185** | Dataset 2 : **mu1979** |
|---|---|---|
| Taille | 14 185 points (> 10 000) | 1 979 points |
| Nature | localités du Maroc | localités d'Oman |
| Référence | 427 377 : meilleure tournée connue (Waterloo, borne inférieure 427 246) | 86 891 : optimum prouvé (Waterloo) |

Rapport de taille : ×7,2. Les deux sont comparés sur les **mêmes tailles d'échantillons** (n = 5 à 1 000) puis sur l'**instance complète**.

Autre instance disponible : `d1655` (1 655 points, perçage de circuits imprimés, TSPLIB, optimum 62 128), déjà dans `data/`. Pour la prendre à la place d'Oman : dans `fonctions.R`, changer la ligne `ACTIFS <- c("mo14185", "mu1979")` en `c("mo14185", "d1655")`, puis relancer le banc d'essai.

## Contenu du dossier

| Fichier | Rôle |
|---|---|
| `app.R` | Application Shiny (3 onglets : Données, Résultats, Test interactif) |
| `fonctions.R` | Côté R : lecture des données, banc d'essai, tableaux, graphiques, connexion à Python |
| `tsp_algos.py` | Côté Python : les 3 algorithmes + versions « sans matrice » (NN et GA) pour les instances complètes |
| `generer_banc_essai.R` | Lance le banc d'essai sans Shiny et écrit le CSV |
| `data/` | `mo14185.tsp`, `mu1979.tsp` (+ `d1655.tsp` en réserve) |
| `resultats/resultats_banc_essai.csv` | Résultats affichés par l'application |

## Installation (une seule fois)

```r
install.packages(c("shiny", "reticulate", "ggplot2"))
reticulate::py_config()            # vérifier quel Python R utilise
reticulate::py_install("numpy")    # numpy est nécessaire
```
Si R n'utilise pas le bon Python : `reticulate::use_python("chemin/vers/python")` avant de lancer.

## Utilisation

- Dans RStudio : ouvrir `app.R` puis **Run App**. Ou dans R : `shiny::runApp("chemin/du/dossier")`.
- Sans Shiny : `Rscript generer_banc_essai.R` dans le dossier (≈ 3 à 4 min).
- **Avant la présentation**, relance le banc d'essai sur ton ordinateur (bouton en bas de l'onglet Résultats) : les temps affichés seront ceux de ta machine.

## Ce que demande le prof → où le trouver

| Demande | Où |
|---|---|
| 3 algorithmes, un par famille, sur les 2 jeux de données | Résultats > Synthèse |
| Qualité de la solution | Résultats > Synthèse (instances complètes, valeur publiée) et Qualité & optimum (échantillons) |
| La solution optimale est-elle atteinte ? | Résultats > Qualité & optimum > tableau « L'optimum est-il atteint ? » (n ≤ 10) |
| Temps d'exécution de chaque algorithme | Résultats > Synthèse et Temps & passage à l'échelle |
| Passage à l'échelle, comparaison des 2 datasets | Résultats > Temps & passage à l'échelle : courbes des 2 datasets et tableau « petit → grand » (facteur de temps et exposant k) |
| Lien Python et R | `reticulate` : R envoie la matrice des distances (ou les coordonnées), Python renvoie circuit, distance, temps |

## Règles du protocole

- Échantillons : n points tirés au hasard (graine fixée, la même pour les deux jeux : résultats reproductibles).
- Genetic Algorithm : population 50, 100 générations, 3 exécutions par taille, moyenne.
- Brute Force : seulement n ≤ 10. Au-delà, le temps est une **estimation** (croissance en (n−1)!, à partir du temps mesuré à n = 10).
- Référence de l'écart : optimum (Brute Force) pour n ≤ 10 ; pour 10 < n ≤ 1 000 l'optimum est inconnu, donc un « juge » extérieur aux 3 algorithmes : Nearest Neighbor suivi de 2-opt (on décroise les arêtes qui se croisent), qui donne une tournée proche de l'optimum (on prend le meilleur des trois pour que l'écart ne soit jamais négatif) ; instance complète : valeur publiée.
- Instance complète : NN et GA en versions « sans matrice » (la matrice 14 185 × 14 185 pèse ≈ 1,6 Go). Autre implémentation que pour les échantillons : on compare les instances complètes entre elles, pas avec la courbe des échantillons.

## Points d'attention

- « 14 185 villes » est un abus de langage : ce sont des localités (villes, villages, douars…).
- **427 377 n'est pas un optimum prouvé** : la page « Log of Computation » de Waterloo donne cette longueur comme meilleure tournée, avec une borne inférieure de 427 246 (écart 0,031 %). On parle donc de « meilleure tournée connue ».
- 86 891 (mu1979) est l'optimum prouvé indiqué par Waterloo (journal de calcul et tableau récapitulatif).
- Les écarts des échantillons (n > 10) sont mesurés par rapport à un juge 2-opt, pas à l'optimum : ils sont indicatifs.
- Les temps dépendent de la machine ; l'ordre de grandeur et les tendances restent les mêmes.
- Le GA (population 50, 100 générations, croisement à un point, sans recherche locale) se dégrade vite quand n augmente : c'est un résultat de l'étude, pas une erreur du code.

## Publier sur GitHub (demandé par le prof)

À faire une seule fois, dans le dossier du projet. Créer d'abord un dépôt **vide** sur github.com (sans README), puis :

```bash
git init
git add .
git commit -m "Projet TSP : 3 algorithmes sur 2 jeux de données (R + Python)"
git branch -M main
git remote add origin https://github.com/asmaebattach4-cmyk/projet-tsp.git
git push -u origin main
```
Mises à jour ensuite : `git add .` · `git commit -m "message"` · `git push`.
Si git demande un mot de passe : GitHub exige un *personal access token* (Settings > Developer settings), pas le mot de passe du compte.

## Dépannage

| Message | Cause / solution |
|---|---|
| `Python module tsp_algos was not found` / `can't open file` | Lancer depuis le dossier du projet (`app.R` et `tsp_algos.py` ensemble) |
| `Fichier introuvable : data/...` | Garder le dossier `data/` à côté de `app.R` |
| `No module named numpy` | `reticulate::py_install("numpy")` |
| `incompatible NumPy binary version` | `install.packages("reticulate")` (version récente) |
| `module '...' has no attribute` | Menu **Session > Restart R**, puis Run App |

## MLOps : automatisation et reproductibilité

À chaque `git push`, GitHub Actions rejoue automatiquement le projet (onglet **Actions** du dépôt).

```
git push  →  GitHub Actions  →  pytest (tests)  →  mini-benchmark  →  résultats (artefact + résumé)
```

| Élément | Fichier | Rôle |
|---|---|---|
| Tests automatiques | `tests/test_algos.py` | tournées valides, Brute Force optimal, GA reproductible (même graine) |
| Mini-benchmark | `bench_ci.py` | 2 jeux de données, n = 5 à 8 ; échoue si un algo bat l'optimum (garde-fou) |
| Intégration continue | `.github/workflows/ci.yml` | lance tests + benchmark, garde le CSV en artefact |
| Reproductibilité | `requirements.txt`, `Dockerfile` | mêmes versions partout ; `docker build -t tsp . && docker run -p 3838:3838 tsp` |

Lancer en local : `pip install -r requirements.txt && pytest -q && python bench_ci.py`
