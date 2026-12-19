"""Mini-benchmark pour la CI : petits échantillons de chaque jeu de données.
Écrit resultats/bench_ci.csv + un résumé Markdown dans l'onglet du run GitHub Actions.
Échoue (code 1) si Brute Force n'est pas optimal : c'est le garde-fou de régression."""
import csv
import os
import random
import sys

import numpy as np

import tsp_algos as t

DATASETS = {"mo14185": "data/mo14185.tsp", "mu1979": "data/mu1979.tsp"}
TAILLES = [5, 6, 7, 8]
SEED = 42


def lire_tsplib(chemin):
    pts, actif = [], False
    with open(chemin) as f:
        for ligne in f:
            ligne = ligne.strip()
            if ligne.startswith("NODE_COORD_SECTION"):
                actif = True
            elif ligne.startswith("EOF"):
                break
            elif actif:
                p = ligne.split()
                pts.append((float(p[1]), float(p[2])))
    return np.array(pts)


def matrice(pts):
    return np.sqrt(((pts[:, None, :] - pts[None, :, :]) ** 2).sum(axis=2))


def main():
    lignes, ok = [], True
    for nom, chemin in DATASETS.items():
        pts = lire_tsplib(chemin)
        for n in TAILLES:
            idx = random.Random(SEED).sample(range(len(pts)), n)
            m = matrice(pts[idx])
            res = {a: t.executer(a, m, 50, 100, SEED)
                   for a in ["Brute Force", "Nearest Neighbor", "Genetic Algorithm"]}
            opt = res["Brute Force"]["distance"]
            for a, r in res.items():
                ecart = 100 * (r["distance"] - opt) / opt
                lignes.append([nom, n, a, round(r["distance"], 1), round(r["temps"], 5), round(ecart, 2)])
                if r["distance"] < opt - 1e-6:
                    ok = False

    os.makedirs("resultats", exist_ok=True)
    with open("resultats/bench_ci.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["Dataset", "n", "Algorithme", "Distance", "Temps_s", "Ecart_%"])
        w.writerows(lignes)

    resume = ["| Dataset | n | Algorithme | Distance | Temps (s) | Écart (%) |", "|---|---|---|---|---|---|"]
    resume += ["| " + " | ".join(map(str, l)) + " |" for l in lignes]
    texte = "\n".join(resume)
    print(texte)
    sortie = os.environ.get("GITHUB_STEP_SUMMARY")
    if sortie:
        with open(sortie, "a") as f:
            f.write("## Résultats du mini-benchmark\n\n" + texte + "\n")

    if not ok:
        print("ERREUR : un algorithme bat l'optimum (Brute Force) !")
        sys.exit(1)


if __name__ == "__main__":
    main()
