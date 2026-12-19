# =====================================================================
#  tsp_algos.py : les 3 algorithmes (un par famille) + fonctions appelées depuis R
#  Exact : Brute Force | Heuristique : Nearest Neighbor | Métaheuristique : Genetic Algorithm
# =====================================================================
import itertools
import math
import random
import time

import numpy as np


def calculate_distance(route, matrix):
    """Distance totale d'un circuit fermé (retour à la ville de départ inclus)."""
    n = len(route)
    return sum(matrix[route[i]][route[(i + 1) % n]] for i in range(n))


def brute_force(matrix):
    """Teste toutes les permutations (ville 0 fixée). Réservé à n <= 10."""
    n = len(matrix)
    best_route, best_distance = None, math.inf
    for perm in itertools.permutations(range(1, n)):
        route = (0,) + perm
        d = calculate_distance(route, matrix)
        if d < best_distance:
            best_distance, best_route = d, route
    return list(best_route), best_distance


def nearest_neighbor(matrix, start=0):
    """Va toujours vers la ville non visitée la plus proche."""
    unvisited = set(range(len(matrix)))
    unvisited.remove(start)
    route = [start]
    while unvisited:
        current = route[-1]
        nxt = min(unvisited, key=lambda c: matrix[current][c])
        route.append(nxt)
        unvisited.remove(nxt)
    return route, calculate_distance(route, matrix)


def genetic_algorithm(matrix, pop_size=50, generations=100):
    n = len(matrix)
    population = [random.sample(range(1, n), n - 1) for _ in range(pop_size)]
    for _ in range(generations):
        population.sort(key=lambda r: calculate_distance([0] + r, matrix))
        new_population = population[:2]
        while len(new_population) < pop_size:
            p1, p2 = random.sample(population[:10], 2)
            cut = random.randint(1, n - 2)
            child = p1[:cut] + [city for city in p2 if city not in p1[:cut]]
            if random.random() < 0.1:
                i, j = random.sample(range(n - 1), 2)
                child[i], child[j] = child[j], child[i]
            new_population.append(child)
        population = new_population
    best_route = [0] + min(population, key=lambda r: calculate_distance([0] + r, matrix))
    return best_route, calculate_distance(best_route, matrix)


# ---------------------------------------------------------------------
#  Fonctions appelées depuis R (reticulate)
# ---------------------------------------------------------------------
def executer(nom, matrice, pop_size=50, generations=100, seed=42):
    """Lance un algo sur la matrice des distances (envoyée par R). Renvoie route (0-based), distance, temps."""
    m = np.asarray(matrice, dtype=float).tolist()      # listes Python : plus rapide que numpy ici
    random.seed(int(seed))
    debut = time.perf_counter()
    if nom == "Brute Force":
        route, dist = brute_force(m)
    elif nom == "Nearest Neighbor":
        route, dist = nearest_neighbor(m)
    elif nom == "Genetic Algorithm":
        route, dist = genetic_algorithm(m, int(pop_size), int(generations))
    else:
        raise ValueError("Algorithme inconnu : " + str(nom))
    temps = time.perf_counter() - debut
    return {"route": [int(i) for i in route], "distance": float(dist), "temps": float(temps)}


def nn_coords(coords):
    """Nearest Neighbor sans matrice (pour les 14 185 points). Longueur arrondie par arête (norme EUC_2D de TSPLIB)."""
    p = np.asarray(coords, dtype=float)
    n = len(p)
    visite = np.zeros(n, dtype=bool)
    route = [0]
    visite[0] = True
    debut = time.perf_counter()
    for _ in range(n - 1):
        d = ((p - p[route[-1]]) ** 2).sum(axis=1)
        d[visite] = np.inf
        nxt = int(d.argmin())
        route.append(nxt)
        visite[nxt] = True
    temps = time.perf_counter() - debut
    q = p[route]
    aretes = np.sqrt(((q - np.roll(q, -1, axis=0)) ** 2).sum(axis=1))
    return {"route": route, "distance": float(np.rint(aretes).sum()), "temps": float(temps)}


def ga_coords(coords, pop_size=50, generations=100, seed=42):
    """Même Genetic Algorithm (mêmes opérateurs, mêmes paramètres), mais SANS matrice des distances.
    Les distances sont calculées à partir des coordonnées avec numpy : indispensable pour les 14 185 points
    (la matrice 14 185 x 14 185 ferait ≈ 1,6 Go en R et bien plus une fois convertie en listes Python)."""
    p = np.asarray(coords, dtype=float)
    n = len(p)
    rng = np.random.default_rng(int(seed))
    pop_size, generations = int(pop_size), int(generations)

    def longueur(route):                                   # route : tableau d'indices (ville 0 incluse)
        q = p[route]
        return float(np.sqrt(((q - np.roll(q, -1, axis=0)) ** 2).sum(axis=1)).sum())

    debut = time.perf_counter()
    population = [rng.permutation(np.arange(1, n)) for _ in range(pop_size)]
    zero = np.array([0])
    for _ in range(generations):
        population.sort(key=lambda r: longueur(np.concatenate([zero, r])))
        nouvelle = population[:2]                                   # élitisme
        while len(nouvelle) < pop_size:
            i1, i2 = rng.choice(10, size=2, replace=False)          # parents : top 10
            p1, p2 = population[i1], population[i2]
            cut = int(rng.integers(1, n - 1))
            masque = np.ones(n, dtype=bool)
            masque[p1[:cut]] = False
            enfant = np.concatenate([p1[:cut], p2[masque[p2]]])     # croisement à un point
            if rng.random() < 0.1:                                  # mutation : échange de 2 villes
                a, b = rng.choice(n - 1, size=2, replace=False)
                enfant[a], enfant[b] = enfant[b], enfant[a]
            nouvelle.append(enfant)
        population = nouvelle
    best = np.concatenate([zero, min(population, key=lambda r: longueur(np.concatenate([zero, r])))])
    temps = time.perf_counter() - debut
    q = p[best]
    aretes = np.sqrt(((q - np.roll(q, -1, axis=0)) ** 2).sum(axis=1))
    return {"route": [int(i) for i in best], "distance": float(np.rint(aretes).sum()), "temps": float(temps)}


def reference_2opt(matrice):
    """Distance de référence (PAS un 4e concurrent) : Nearest Neighbor puis 2-opt.
    2-opt : tant que deux arêtes se croisent, on les décroise (on inverse le morceau entre elles).
    Donne une tournée en général proche de l'optimum : sert de « juge » pour calculer l'écart quand l'optimum est inconnu."""
    D = np.asarray(matrice, dtype=float)
    n = len(D)
    m = D.tolist()
    r = np.array(nearest_neighbor(m)[0])
    if n < 4:
        return float(sum(D[r[i], r[(i + 1) % n]] for i in range(n)))
    ameliore = True
    passes = 0
    while ameliore and passes < 200:
        ameliore = False
        passes += 1
        for i in range(n - 2):
            a, b = r[i], r[i + 1]
            j = np.arange(i + 2, n if i > 0 else n - 1)           # arêtes (r[j], r[j+1]) ; pas deux arêtes voisines
            if len(j) == 0:
                continue
            c = r[j]
            d = r[(j + 1) % n]
            delta = D[a, c] + D[b, d] - D[a, b] - D[c, d]
            k = int(delta.argmin())
            if delta[k] < -1e-9:
                jj = int(j[k])
                r[i + 1:jj + 1] = r[i + 1:jj + 1][::-1].copy()
                ameliore = True
    return float(D[r, np.roll(r, -1)].sum())
