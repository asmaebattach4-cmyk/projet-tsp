"""Tests automatiques des 3 algorithmes (lancés par GitHub Actions à chaque push)."""
import os
import random
import sys

import numpy as np
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import tsp_algos as t


def petite_matrice(n=7, seed=1):
    rng = np.random.default_rng(seed)
    pts = rng.random((n, 2)) * 100
    return np.sqrt(((pts[:, None, :] - pts[None, :, :]) ** 2).sum(axis=2)).tolist()


def est_tournee_valide(route, n):
    return sorted(route) == list(range(n)) and route[0] == 0


def test_brute_force_valide():
    m = petite_matrice()
    route, dist = t.brute_force(m)
    assert est_tournee_valide(route, len(m))
    assert dist == pytest.approx(t.calculate_distance(route, m))


def test_nearest_neighbor_valide():
    m = petite_matrice(12)
    route, dist = t.nearest_neighbor(m)
    assert est_tournee_valide(route, len(m))
    assert dist == pytest.approx(t.calculate_distance(route, m))


def test_genetic_valide():
    m = petite_matrice(12)
    random.seed(0)
    route, dist = t.genetic_algorithm(m, pop_size=20, generations=20)
    assert est_tournee_valide(route, len(m))
    assert dist == pytest.approx(t.calculate_distance(route, m))


def test_brute_force_est_optimal():
    """Brute Force ne doit jamais être battu par les deux autres."""
    m = petite_matrice(7)
    _, d_bf = t.brute_force(m)
    _, d_nn = t.nearest_neighbor(m)
    random.seed(0)
    _, d_ga = t.genetic_algorithm(m, 30, 30)
    assert d_bf <= d_nn + 1e-9
    assert d_bf <= d_ga + 1e-9


def test_genetic_reproductible():
    """Même graine => même résultat."""
    m = petite_matrice(10)
    r1 = t.executer("Genetic Algorithm", m, 20, 20, seed=5)
    r2 = t.executer("Genetic Algorithm", m, 20, 20, seed=5)
    assert r1["distance"] == r2["distance"]
