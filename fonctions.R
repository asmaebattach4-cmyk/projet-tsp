# =====================================================================
#  fonctions.R : tout ce qui est "calcul" et "graphique" côté R
#   - connexion R <-> Python (reticulate)
#   - lecture des 2 jeux de données (format TSPLIB)
#   - banc d'essai : mêmes 3 algorithmes, tailles croissantes, sur chaque jeu de données
#   - tableaux et graphiques (ggplot2)
# =====================================================================
library(reticulate)
library(ggplot2)

# ---- Connexion R <-> Python ------------------------------------------
# (si besoin, avant de lancer :  reticulate::use_python("chemin/vers/python"))
# source_python() relit toujours tsp_algos.py : pas d'ancienne version restée en mémoire.
py <- new.env()
source_python("tsp_algos.py", envir = py)

# ---- Les jeux de données ---------------------------------------------
# Tous les jeux disponibles ; ACTIFS = les 2 utilisés par le projet (changer cette ligne pour en changer :
# par exemple c("mo14185", "d1655"), puis relancer le banc d'essai).
DISPONIBLES <- list(
  mo14185 = list(
    id = "mo14185", nom = "Maroc · mo14185",
    fichier = "data/mo14185.tsp",
    reference = 427377, ref_nom = "meilleure tournée connue (Waterloo)",
    source = "Waterloo, « National TSPs » (données de la National Imagery and Mapping Agency)",
    nature = "localités du Maroc (villes, villages, douars…)",
    orientation = "nord_ouest"),            # x = latitude Nord, y = longitude Ouest
  mu1979 = list(
    id = "mu1979", nom = "Oman · mu1979",
    fichier = "data/mu1979.tsp",
    reference = 86891, ref_nom = "optimum (Waterloo)",
    source = "Waterloo, « National TSPs » (données de la National Imagery and Mapping Agency)",
    nature = "localités d'Oman",
    orientation = "nord_est"),              # x = latitude Nord, y = longitude Est
  d1655 = list(
    id = "d1655", nom = "d1655 · forage",
    fichier = "data/d1655.tsp",
    reference = 62128, ref_nom = "optimum (TSPLIB)",
    source = "TSPLIB (Reinelt), problème de perçage de circuits imprimés",
    nature = "trous à percer sur une carte électronique",
    orientation = "brut"))
ACTIFS   <- c("mo14185", "mu1979")
DATASETS <- DISPONIBLES[ACTIFS]

lire_tsplib <- function(chemin) {
  if (!file.exists(chemin)) stop("Fichier introuvable : ", chemin, " (dossier data/ à côté de app.R)")
  l <- trimws(readLines(chemin, warn = FALSE))
  debut <- which(startsWith(l, "NODE_COORD_SECTION")) + 1
  fin <- which(startsWith(l, "EOF")) - 1
  if (length(fin) == 0) fin <- length(l)
  bloc <- l[debut:fin]
  bloc <- bloc[nzchar(bloc)]
  m <- do.call(rbind, strsplit(bloc, "\\s+"))
  data.frame(id = as.integer(m[, 1]), x = as.numeric(m[, 2]), y = as.numeric(m[, 3]))
}
VILLES <- lapply(DATASETS, function(d) lire_tsplib(d$fichier))
nb_villes <- function(ds) nrow(VILLES[[ds]])
fmt_int <- function(x) formatC(x, format = "d", big.mark = " ")
etiquette_ds <- function(ds) paste0(DISPONIBLES[[ds]]$nom, " (", fmt_int(nb_villes(ds)), " points)")

# ---- Constantes du protocole ------------------------------------------------
TAILLES_ESSAI <- c(5, 6, 7, 8, 9, 10, 20, 50, 100, 200, 500, 1000)
NB_RUNS <- 3; POP <- 50; GEN <- 100
FICHIER_CSV <- "resultats/resultats_banc_essai.csv"
ALGOS    <- c("Brute Force", "Nearest Neighbor", "Genetic Algorithm")
COULEURS <- c("Brute Force" = "#1d348a", "Nearest Neighbor" = "#2a8f8f", "Genetic Algorithm" = "#b84c65")

# ---- Banc d'essai -------------------------------------------------------------------
# Pour chaque jeu de données et chaque taille n : échantillon de n points tirés au hasard
# (même graine pour les 2 jeux) -> Nearest Neighbor, Genetic Algorithm (nb_runs exécutions)
# et Brute Force seulement si n <= 10. Puis l'instance complète : NN et GA sans matrice.
# Référence de l'écart : optimum (Brute Force) si n <= 10 ; sinon « juge » Nearest Neighbor + 2-opt
# (on prend le meilleur des trois pour que l'écart ne soit jamais négatif) ;
# instance complète : valeur publiée (voir DATASETS).
banc_un_dataset <- function(ds, tailles, nb_runs, pop, gen, graine, complet, progres) {
  villes <- VILLES[[ds]]; N <- nrow(villes); lignes <- list()
  add <- function(...) lignes[[length(lignes) + 1]] <<- data.frame(Dataset = ds, ..., stringsAsFactors = FALSE)
  for (n in sort(tailles[tailles < N])) {
    progres(paste0(DATASETS[[ds]]$id, " : n = ", n))
    set.seed(graine + n)
    pts <- villes[sample(N, n), c("x", "y")]
    D <- as.matrix(dist(pts))                                      # matrice des distances (R)
    nn <- py$executer("Nearest Neighbor", D, 50L, 100L, 1L)        # algorithmes (Python)
    ga <- lapply(seq_len(nb_runs), function(s)
      py$executer("Genetic Algorithm", D, as.integer(pop), as.integer(gen), as.integer(s)))
    d_ga <- vapply(ga, function(r) r$distance, numeric(1))
    t_ga <- vapply(ga, function(r) r$temps, numeric(1))
    petit <- n <= 10
    if (petit) {
      bf <- py$executer("Brute Force", D, 50L, 100L, 1L)
      ref <- bf$distance; nom_ref <- "optimum (Brute Force)"
      add(n = n, Algorithme = "Brute Force", Distance = bf$distance, Temps = bf$temps, Ecart = 0,
          Optimum = "Oui (garanti)", Reference = nom_ref)
    } else {
      ref <- min(nn$distance, d_ga, py$reference_2opt(D)); nom_ref <- "référence 2-opt"   # juge extérieur, pas un 4e concurrent
    }
    add(n = n, Algorithme = "Nearest Neighbor", Distance = nn$distance, Temps = nn$temps,
        Ecart = (nn$distance - ref) / ref * 100,
        Optimum = if (petit) ifelse(abs(nn$distance - ref) < 1e-6, "Oui", "Non") else "inconnu",
        Reference = nom_ref)
    add(n = n, Algorithme = "Genetic Algorithm", Distance = mean(d_ga), Temps = mean(t_ga),
        Ecart = (mean(d_ga) - ref) / ref * 100,
        Optimum = if (petit) sprintf("%d/%d runs", sum(abs(d_ga - ref) < 1e-6), nb_runs) else "inconnu",
        Reference = nom_ref)
  }
  if (complet) {
    ref <- DATASETS[[ds]]$reference; nom_ref <- DATASETS[[ds]]$ref_nom
    coords <- as.matrix(villes[, c("x", "y")])
    add(n = N, Algorithme = "Brute Force", Distance = NA_real_, Temps = NA_real_, Ecart = NA_real_,
        Optimum = "Impossible", Reference = nom_ref)
    progres(paste0(ds, " : instance complète, Nearest Neighbor"))
    r <- py$nn_coords(coords)                                      # sans matrice (coordonnées)
    add(n = N, Algorithme = "Nearest Neighbor", Distance = r$distance, Temps = r$temps,
        Ecart = (r$distance - ref) / ref * 100, Optimum = "Non", Reference = nom_ref)
    progres(paste0(ds, " : instance complète, Genetic Algorithm"))
    ga <- lapply(seq_len(nb_runs), function(s)
      py$ga_coords(coords, as.integer(pop), as.integer(gen), as.integer(s)))
    d_ga <- vapply(ga, function(r) r$distance, numeric(1))
    t_ga <- vapply(ga, function(r) r$temps, numeric(1))
    add(n = N, Algorithme = "Genetic Algorithm", Distance = mean(d_ga), Temps = mean(t_ga),
        Ecart = (mean(d_ga) - ref) / ref * 100, Optimum = "Non", Reference = nom_ref)
  }
  do.call(rbind, lignes)
}

lancer_banc_essai <- function(datasets = names(DATASETS), tailles = TAILLES_ESSAI, nb_runs = NB_RUNS,
                              pop = POP, gen = GEN, graine = 0, complet = TRUE,
                              progres = function(detail) invisible(NULL)) {
  do.call(rbind, lapply(datasets, banc_un_dataset, tailles = tailles, nb_runs = nb_runs, pop = pop,
                        gen = gen, graine = graine, complet = complet, progres = progres))
}

charger_csv <- function() {
  if (!file.exists(FICHIER_CSV)) return(NULL)
  read.csv(FICHIER_CSV, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
}
sauver_csv <- function(df) {
  dir.create(dirname(FICHIER_CSV), showWarnings = FALSE)
  write.csv(df, FICHIER_CSV, row.names = FALSE, fileEncoding = "UTF-8")
}

# ---- Outils d'affichage ---------------------------------------------------------------
fmt_num <- function(x, d = 1) ifelse(is.na(x), "—", formatC(x, format = "f", digits = d, big.mark = " "))
fmt_sig <- function(x) vapply(x, function(v) if (is.na(v)) "—" else format(signif(v, 3), scientific = FALSE), "")
est_complet <- function(df) df$n == vapply(df$Dataset, nb_villes, integer(1))
ordre_ds <- function(df) match(df$Dataset, names(DATASETS))
facette_ds <- function(df) {
  df$Dataset <- factor(df$Dataset, levels = names(DATASETS), labels = vapply(names(DATASETS), etiquette_ds, ""))
  df
}

# Brute Force au-delà de n0 : estimation (croissance en (n-1)!) à partir du temps mesuré à n0
log10_temps_bf <- function(n, n0, t0) log10(t0) + (lgamma(n) - lgamma(n0)) / log(10)
format_duree <- function(l10) {
  if (l10 > 15) return(paste0("≈ 10^", round(l10 - log10(3.15e7)), " ans"))
  s <- 10^l10
  if (s < 60) sprintf("≈ %.1f s", s)
  else if (s < 3600) sprintf("≈ %.1f min", s / 60)
  else if (s < 86400) sprintf("≈ %.1f h", s / 3600)
  else if (s < 3.15e7) sprintf("≈ %.1f jours", s / 86400)
  else sprintf("≈ %.1f ans", s / 3.15e7)
}

# ---- Tableaux --------------------------------------------------------------------------
tab_resultats <- function(df) {
  df <- df[order(ordre_ds(df), df$n, match(df$Algorithme, ALGOS)), ]
  data.frame(Dataset = df$Dataset, n = as.integer(df$n), Algorithme = df$Algorithme,
             Distance = fmt_num(df$Distance, 1), `Temps (s)` = fmt_sig(df$Temps),
             `Écart (%)` = fmt_num(df$Ecart, 2), Optimum = df$Optimum, `Référence` = df$Reference,
             check.names = FALSE, stringsAsFactors = FALSE)
}

# Synthèse : une ligne par (dataset, algorithme) = les 3 critères du prof en un coup d'œil
synthese <- function(df) {
  lignes <- list()
  for (ds in names(DATASETS)) for (a in ALGOS) {
    d <- df[df$Dataset == ds & df$Algorithme == a, ]
    comp <- d[est_complet(d), ]
    p <- d[d$n <= 10, ]
    g <- d[!est_complet(d) & d$n == max(df$n[df$Dataset == ds & !est_complet(df)]), ]
    opt <- if (!nrow(p)) "—" else if (a == "Brute Force") "toujours (exact)" else if (a == "Nearest Neighbor")
      sprintf("%d/%d tailles", sum(p$Optimum == "Oui"), nrow(p)) else {
        k <- as.integer(sub("/.*", "", p$Optimum)); m <- as.integer(sub(".*/([0-9]+) runs", "\\1", p$Optimum))
        sprintf("%d/%d runs", sum(k), sum(m)) }
    lignes[[length(lignes) + 1]] <- data.frame(
      Dataset = DATASETS[[ds]]$nom, Algorithme = a,
      `Optimum atteint (n ≤ 10)` = opt,
      `Écart moyen (n ≤ 10, %)` = if (nrow(p)) fmt_num(mean(p$Ecart), 2) else "—",
      `Temps à n = 1 000 (s)` = if (nrow(g) && !is.na(g$Temps)) fmt_sig(g$Temps) else "impossible",
      `Instance complète : écart (%)` = if (nrow(comp) && !is.na(comp$Ecart)) fmt_num(comp$Ecart, 1) else "impossible",
      `Instance complète : temps (s)` = if (nrow(comp) && !is.na(comp$Temps)) fmt_sig(comp$Temps) else "impossible",
      check.names = FALSE, stringsAsFactors = FALSE)
  }
  do.call(rbind, lignes)
}

tab_optimum <- function(df) {
  t <- df[df$n <= 10, ]
  t <- t[order(ordre_ds(t), t$n, match(t$Algorithme, ALGOS)), ]
  data.frame(Dataset = unname(vapply(t$Dataset, function(d) DATASETS[[d]]$nom, "")), n = as.integer(t$n), Algorithme = t$Algorithme,
             Distance = fmt_num(t$Distance, 1), `Écart (%)` = fmt_num(t$Ecart, 2), `Optimum atteint ?` = t$Optimum,
             check.names = FALSE, stringsAsFactors = FALSE)
}

# Passage à l'échelle : instance complète du petit dataset -> instance complète du grand dataset
tab_echelle_complet <- function(df) {
  ds <- names(DATASETS)[order(vapply(names(DATASETS), nb_villes, 1L))]
  s <- ds[1]; b <- ds[2]; ns <- nb_villes(s); nb <- nb_villes(b)
  lignes <- lapply(c("Nearest Neighbor", "Genetic Algorithm"), function(a) {
    ps <- df[df$Dataset == s & df$Algorithme == a & est_complet(df), ]
    pb <- df[df$Dataset == b & df$Algorithme == a & est_complet(df), ]
    rt <- pb$Temps / ps$Temps
    d <- data.frame(Algorithme = a, `Taille (×)` = fmt_num(nb / ns, 1),
                    t1 = fmt_sig(ps$Temps), t2 = fmt_sig(pb$Temps), `Temps (×)` = fmt_num(rt, 1),
                    `Exposant k (temps ∝ n^k)` = fmt_num(log(rt) / log(nb / ns), 2),
                    e1 = fmt_num(ps$Ecart, 1), e2 = fmt_num(pb$Ecart, 1), check.names = FALSE, stringsAsFactors = FALSE)
    names(d)[c(3, 4, 7, 8)] <- c(paste0("Temps ", fmt_int(ns), " pts (s)"), paste0("Temps ", fmt_int(nb), " pts (s)"),
                                 paste0("Écart ", fmt_int(ns), " pts (%)"), paste0("Écart ", fmt_int(nb), " pts (%)"))
    d
  })
  do.call(rbind, lignes)
}

# ---- Graphiques : banc d'essai ---------------------------------------------------------------
theme_tsp <- function() theme_minimal(base_size = 14) +
  theme(plot.title = element_text(colour = "#1d348a", face = "bold"),
        strip.text = element_text(face = "bold", colour = "#1d348a"),
        legend.position = "bottom")

plot_bench_qualite <- function(df) {
  d <- df[df$Algorithme != "Brute Force" & !est_complet(df), ]
  d$Ecart <- pmax(d$Ecart, 0)
  ggplot(facette_ds(d), aes(n, Ecart, colour = Algorithme)) +
    geom_line(linewidth = 1) + geom_point(size = 2.5) +
    geom_vline(xintercept = 10.5, linetype = "dashed", colour = "grey55") +
    facet_wrap(~Dataset) +
    scale_x_log10(breaks = c(5, 10, 20, 50, 100, 200, 500, 1000)) +
    scale_y_sqrt(breaks = c(0, 10, 100, 500, 1000, 1500)) +
    scale_colour_manual(values = COULEURS) +
    labs(title = "Qualité des solutions selon la taille",
         subtitle = "Avant le pointillé : référence = optimum (Brute Force).\nAprès : référence = Nearest Neighbor + 2-opt (proche de l'optimum).",
         x = "Nombre de points n (échelle log)", y = "Écart par rapport à la référence (%, échelle racine)", colour = NULL) +
    theme_tsp()
}

plot_bench_temps <- function(df) {
  d <- df[!is.na(df$Temps), c("Dataset", "n", "Algorithme", "Temps")]
  d$Type <- ifelse(est_complet(d), "instance complète (sans matrice)", "échantillon")
  est <- NULL
  for (ds in unique(df$Dataset)) {
    bf <- df[df$Dataset == ds & df$Algorithme == "Brute Force" & !is.na(df$Temps), ]
    if (nrow(bf)) { n0 <- max(bf$n); t0 <- bf$Temps[bf$n == n0]; ns <- n0:20
      est <- rbind(est, data.frame(Dataset = ds, n = ns, Algorithme = "Brute Force",
                                   Temps = 10^log10_temps_bf(ns, n0, t0), Type = "estimation (factorielle)")) }
  }
  d <- rbind(d, est)
  ech <- d[d$Type != "instance complète (sans matrice)", ]
  ggplot(facette_ds(ech), aes(n, Temps, colour = Algorithme, linetype = Type)) +
    geom_line(linewidth = 1) +
    geom_point(data = facette_ds(ech[ech$Type == "échantillon", ]), size = 2.3) +
    geom_point(data = facette_ds(d[d$Type == "instance complète (sans matrice)", ]), shape = 17, size = 3.8,
               show.legend = FALSE) +
    facet_wrap(~Dataset) +
    scale_x_log10(breaks = c(5, 10, 100, 1000, 10000)) + scale_y_log10() +
    scale_colour_manual(values = COULEURS) +
    scale_linetype_manual(values = c("échantillon" = "solid", "estimation (factorielle)" = "dashed")) +
    labs(title = "Temps d'exécution et passage à l'échelle",
         subtitle = "Triangles : instance complète (versions sans matrice, autre implémentation : à lire séparément).",
         x = "Nombre de points n (échelle log)", y = "Temps en secondes (échelle log)", linetype = NULL, colour = NULL) +
    theme_tsp()
}

plot_bench_complet <- function(df) {
  d <- df[est_complet(df) & df$Algorithme != "Brute Force" & !is.na(df$Ecart), ]
  d$Algorithme <- factor(d$Algorithme, levels = ALGOS)
  base <- 1
  ggplot(facette_ds(d), aes(Algorithme, colour = Algorithme)) +
    geom_segment(aes(xend = Algorithme, y = base, yend = pmax(Ecart, base)), linewidth = 22, lineend = "butt") +
    geom_text(aes(y = pmax(Ecart, base), label = paste0(formatC(Ecart, format = "f", digits = 1, big.mark = " "), " %")),
              vjust = -0.7, fontface = "bold", colour = "black") +
    facet_wrap(~Dataset) +
    scale_colour_manual(values = COULEURS, guide = "none") +
    scale_y_log10(expand = expansion(mult = c(0, 0.3))) + coord_cartesian(ylim = c(base, NA)) +
    labs(title = "Instance complète : écart par rapport à la référence",
         subtitle = "Brute Force : impossible ((n−1)! circuits). Échelle logarithmique.", x = NULL, y = "Écart (%)") +
    theme_tsp()
}

# ---- Cartes et circuits ----------------------------------------------------------------------
# Orientation des cartes (affichage seulement : les algorithmes gardent les coordonnées du fichier).
#  Maroc : x = latitude Nord, y = longitude Ouest -> abscisse = -y.  Oman : y = longitude Est -> abscisse = y.
#  Ordonnée = x (nord en haut).  d1655 : coordonnées telles quelles.
vers_carte <- function(d, ds) {
  o <- DISPONIBLES[[ds]]$orientation
  if (o == "nord_ouest") { d$px <- -d$y; d$py <- d$x }
  else if (o == "nord_est") { d$px <- d$y; d$py <- d$x }
  else { d$px <- d$x; d$py <- d$y }
  d
}

plot_carte <- function(ds, res = NULL) {
  p <- ggplot(vers_carte(VILLES[[ds]], ds), aes(px, py)) +
    geom_point(size = if (nb_villes(ds) > 5000) 0.4 else 0.8, colour = "#b7c1e0") +
    coord_equal() + theme_void(base_size = 14) +
    labs(title = paste0(DATASETS[[ds]]$nom, " : ", fmt_int(nb_villes(ds)), " points"))
  if (!is.null(res) && res$mode == "echantillon" && res$dataset == ds) {
    p <- p + geom_point(data = vers_carte(res$coords, ds), size = 2, colour = "#1d348a") +
      labs(subtitle = paste0("En bleu foncé : l'échantillon de ", nrow(res$coords), " points"))
  }
  p + theme(plot.title = element_text(colour = "#1d348a", face = "bold"))
}

plot_circuits <- function(res) {
  morceaux <- lapply(names(res$routes), function(a) {
    r <- res$routes[[a]]
    d <- res$table$Distance[res$table$Algorithme == a]
    pts <- vers_carte(res$coords[c(r, r[1]), c("x", "y")], res$dataset)
    pts$Panneau <- paste0(a, "\nDistance = ", format(round(d, 1), big.mark = " "))
    pts$algo <- a
    pts
  })
  d <- do.call(rbind, morceaux)
  p <- ggplot(d, aes(px, py, colour = algo)) +
    geom_path(linewidth = if (nrow(res$coords) > 2000) 0.15 else 0.6) +
    scale_colour_manual(values = COULEURS, guide = "none") +
    facet_wrap(~Panneau) + coord_equal() + theme_void(base_size = 14) +
    theme(strip.text = element_text(face = "bold", colour = "#1d348a"))
  if (nrow(res$coords) <= 200) p <- p + geom_point(size = 1.2)
  p
}

plot_test_temps <- function(res) {
  tt <- res$table[!is.na(res$table$Temps), ]
  base <- min(tt$Temps) / 10     # barres à base fixe (échelle log)
  ggplot(tt, aes(Algorithme, Temps, colour = Algorithme)) +
    geom_segment(aes(xend = Algorithme, y = base, yend = Temps), linewidth = 18, lineend = "butt") +
    geom_text(aes(label = paste0(signif(Temps, 2), " s")), vjust = -0.8, fontface = "bold", colour = "black") +
    scale_colour_manual(values = COULEURS, guide = "none") +
    scale_y_log10(expand = expansion(mult = c(0, 0.25))) +
    coord_cartesian(ylim = c(base, NA)) +
    labs(title = "Temps d'exécution (échelle log)", x = NULL, y = NULL) + theme_tsp()
}
