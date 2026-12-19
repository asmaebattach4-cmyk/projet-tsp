# =====================================================================
#  Application Shiny : TSP, 3 algorithmes (1 par famille) sur 2 jeux de données
#  R (ce fichier + fonctions.R) : interface, données, graphiques
#  Python (tsp_algos.py, via reticulate) : les 3 algorithmes
#  Lancer :  shiny::runApp("chemin/du/dossier")   ou bouton "Run App" dans RStudio
# =====================================================================
library(shiny)
source("fonctions.R")

CSS <- "
  body { background: #fafbfd; }
  .navbar-default { background-color: #1d348a; border-color: #1d348a; }
  .navbar-default .navbar-brand, .navbar-default .navbar-nav > li > a { color: #fff !important; }
  .navbar-default .navbar-nav > .active > a { background-color: #14246b !important; }
  h3, h4 { color: #1d348a; font-weight: 700; }
  h4 { margin-top: 26px; font-size: 16px; }
  .btn-primary { background-color: #1d348a; border-color: #1d348a; }
  .well { background: #f4f6fb; border: none; }
  .nav-tabs { margin-bottom: 14px; }
  .note { color: #5a6275; font-size: 13px; }
  details { margin-top: 28px; padding: 10px 14px; background: #f4f6fb; border-radius: 6px; }
  details summary { cursor: pointer; font-weight: 600; color: #1d348a; }
  table { font-size: 13.5px; }
"

bloc_dataset <- function(ds) {
  d <- DATASETS[[ds]]
  column(6,
    plotOutput(paste0("carte_", ds), height = "430px"),
    p(strong(d$nom), " : ", fmt_int(nb_villes(ds)), " points, ", d$nature, "."),
    p(class = "note", "Source : ", d$source, ". Distance euclidienne (EUC_2D). ",
      "Référence : ", strong(fmt_int(d$reference)), " (", d$ref_nom, ")."))
}

ui <- navbarPage(
  title = "TSP · 3 algorithmes · 2 jeux de données",
  header = tags$head(tags$style(HTML(CSS))),

  # ---------------- Données ----------------
  tabPanel("Données",
    fluidRow(lapply(names(DATASETS), bloc_dataset)),
    p(class = "note", "Pour tester les algorithmes à différentes tailles, on tire des échantillons de n points au hasard ",
      "dans chaque jeu de données (même graine pour les deux) ; puis on lance l'instance complète.")),

  # ---------------- Résultats ----------------
  tabPanel("Résultats",
    p(class = "note", textOutput("b_resume")),
    tabsetPanel(
      tabPanel("Synthèse",
        h4("Les 3 algorithmes sur les 2 jeux de données"),
        tableOutput("b_synthese"),
        plotOutput("b_complet", height = "380px")),
      tabPanel("Qualité & optimum",
        plotOutput("b_qualite", height = "400px"),
        h4("L'optimum est-il atteint ? (n ≤ 10 : Brute Force donne l'optimum)"),
        tableOutput("b_optimum")),
      tabPanel("Temps & passage à l'échelle",
        plotOutput("b_temps", height = "400px"),
        h4("Quand on passe du petit au grand jeu de données (instances complètes)"),
        tableOutput("b_echelle_complet"),
        p(class = "note", "k = exposant de croissance : un temps proportionnel à n^k. Plus k est grand, plus l'algorithme passe mal à l'échelle. ",
          "Courbe pointillée du Brute Force au-delà de n = 10 : estimation (croissance en (n−1)!).")),
      tabPanel("Tableau complet",
        downloadButton("b_dl", "Télécharger (CSV)"), br(), br(),
        tableOutput("b_table"))),
    tags$details(
      tags$summary("Relancer le banc d'essai (≈ 3 à 4 min, le CSV est mis à jour)"),
      br(),
      checkboxInput("b_complet", paste0("Inclure les instances complètes (", paste(fmt_int(vapply(names(DATASETS), nb_villes, 1L)), collapse = " et "), " points)"), TRUE),
      p(class = "note", "Protocole : n = 5 à 10, 20, 50, 100, 200, 500, 1 000 · GA : population 50, 100 générations, 3 exécutions (moyenne) · ",
        "Brute Force seulement pour n ≤ 10."),
      actionButton("b_go", "Relancer", class = "btn-primary"))),

  # ---------------- Test interactif ----------------
  tabPanel("Test interactif",
    sidebarLayout(
      sidebarPanel(width = 3,
        selectInput("ds", "Jeu de données", setNames(names(DATASETS), vapply(names(DATASETS), etiquette_ds, ""))),
        radioButtons("mode", NULL, c("Échantillon de n points" = "echantillon", "Instance complète" = "complet")),
        conditionalPanel("input.mode == 'echantillon'",
          sliderInput("n", "Nombre de points n", min = 5, max = 1000, value = 10, step = 1),
          checkboxGroupInput("algos", "Algorithmes", ALGOS, selected = c("Nearest Neighbor", "Genetic Algorithm")),
          helpText("Brute Force : seulement si n ≤ 10.")),
        conditionalPanel("input.mode == 'complet'",
          helpText("Nearest Neighbor et Genetic Algorithm (versions sans matrice). Brute Force : impossible.")),
        actionButton("go", "Lancer", class = "btn-primary", width = "100%"),
        tags$details(tags$summary("Paramètres avancés"), br(),
          numericInput("pop_size", "GA : population", value = POP, min = 10, step = 10),
          numericInput("generations", "GA : générations", value = GEN, min = 10, step = 10))),
      mainPanel(width = 9, tabsetPanel(
        tabPanel("Circuits", plotOutput("circuits", height = "540px")),
        tabPanel("Comparaison", br(), tableOutput("tableau"), p(class = "note", textOutput("reference")),
                 plotOutput("g_temps", height = "320px", width = "60%")))))))

server <- function(input, output, session) {

  # ================= Données =================
  for (ds in names(DATASETS)) local({
    d <- ds
    output[[paste0("carte_", d)]] <- renderPlot(plot_carte(d))
  })

  # ================= Résultats =================
  bench <- reactiveVal(charger_csv())

  output$b_resume <- renderText({
    if (is.null(bench())) "Aucun résultat : ouvre « Relancer le banc d'essai » en bas de page."
    else paste0("Résultats lus dans ", FICHIER_CSV, ". Les temps dépendent de la machine ; les tendances, non.")
  })

  observeEvent(input$b_go, {
    res <- tryCatch(
      withProgress(message = "Banc d'essai en cours...", value = 0, {
        etapes <- length(names(DATASETS)) * (length(TAILLES_ESSAI) + 2 * input$b_complet)
        lancer_banc_essai(complet = input$b_complet, progres = function(d) incProgress(1 / etapes, detail = d))
      }),
      error = function(e) { showNotification(paste("Erreur :", conditionMessage(e)), type = "error", duration = NULL); NULL })
    req(res)
    bench(res)
    tryCatch(sauver_csv(res), error = function(e)
      showNotification("Résultats affichés, mais le CSV n'a pas pu être écrit (ouvert dans Excel ?).", type = "warning"))
    showNotification(paste0("Banc d'essai terminé : ", nrow(res), " lignes."), type = "message")
  })

  output$b_synthese <- renderTable({ req(bench()); synthese(bench()) })
  output$b_complet <- renderPlot({ req(bench()); plot_bench_complet(bench()) })
  output$b_qualite <- renderPlot({ req(bench()); plot_bench_qualite(bench()) })
  output$b_optimum <- renderTable({ req(bench()); tab_optimum(bench()) })
  output$b_temps <- renderPlot({ req(bench()); plot_bench_temps(bench()) })
  output$b_echelle_complet <- renderTable({ req(bench()); tab_echelle_complet(bench()) })
  output$b_table <- renderTable({ req(bench()); tab_resultats(bench()) })
  output$b_dl <- downloadHandler(filename = "resultats_banc_essai.csv",
    content = function(file) write.csv(bench(), file, row.names = FALSE, fileEncoding = "UTF-8"))

  # ================= Test interactif =================
  observe({                      # le curseur ne dépasse jamais la taille du jeu de données choisi
    req(input$ds)
    nmax <- min(1000, nb_villes(input$ds) - 1)
    updateSliderInput(session, "n", max = nmax, value = min(isolate(input$n), nmax))
  })

  results <- eventReactive(input$go, {
    ds <- input$ds; villes <- VILLES[[ds]]; N <- nrow(villes); ref_pub <- DATASETS[[ds]]$reference
    withProgress(message = "Calcul en cours...", value = 0, {
      if (input$mode == "complet") {
        coords <- as.matrix(villes[, c("x", "y")])
        incProgress(0.3, detail = paste("Nearest Neighbor sur", fmt_int(N), "points"))
        r1 <- py$nn_coords(coords)
        incProgress(0.3, detail = paste("Genetic Algorithm sur", fmt_int(N), "points"))
        r2 <- py$ga_coords(coords, as.integer(input$pop_size), as.integer(input$generations), 42L)
        tab <- data.frame(Algorithme = ALGOS, Distance = c(NA, r1$distance, r2$distance),
                          Temps = c(NA, r1$temps, r2$temps), stringsAsFactors = FALSE)
        tab$Ecart <- (tab$Distance - ref_pub) / ref_pub * 100
        tab$Optimum <- c("Impossible", "Non", "Non")
        return(list(mode = "complet", dataset = ds, coords = villes,
                    routes = list("Nearest Neighbor" = unlist(r1$route) + 1L, "Genetic Algorithm" = unlist(r2$route) + 1L),
                    table = tab, ref = paste0("Référence : ", DATASETS[[ds]]$ref_nom, " = ", fmt_int(ref_pub),
                                              ". Brute Force : impossible à cette taille.")))
      }
      set.seed(0)
      pts <- villes[sample(N, input$n), c("x", "y")]
      rownames(pts) <- NULL
      D <- as.matrix(dist(pts))
      algos <- input$algos
      if ("Brute Force" %in% algos && input$n > 10) {
        showNotification("Brute Force ignoré : n > 10 (temps trop long).", type = "warning")
        algos <- setdiff(algos, "Brute Force")
      }
      validate(need(length(algos) > 0, "Choisis au moins un algorithme."))
      routes <- list(); lignes <- list()
      for (a in algos) {
        incProgress(1 / length(algos), detail = a)
        r <- py$executer(a, D, as.integer(input$pop_size), as.integer(input$generations), 42L)
        routes[[a]] <- unlist(r$route) + 1L
        lignes[[a]] <- data.frame(Algorithme = a, Distance = r$distance, Temps = r$temps, stringsAsFactors = FALSE)
      }
      tab <- do.call(rbind, lignes)
      if ("Brute Force" %in% algos) {
        ref <- tab$Distance[tab$Algorithme == "Brute Force"]
        nom_ref <- "Référence : optimum trouvé par Brute Force"
        tab$Optimum <- ifelse(tab$Algorithme == "Brute Force", "Oui (garanti)",
                              ifelse(abs(tab$Distance - ref) < 1e-6, "Oui", "Non"))
      } else {
        ref <- min(tab$Distance, py$reference_2opt(D)); nom_ref <- "Référence : Nearest Neighbor + 2-opt (l'optimum est inconnu)"
        tab$Optimum <- "inconnu"
      }
      tab$Ecart <- (tab$Distance - ref) / ref * 100
      list(mode = "echantillon", dataset = ds, coords = pts, routes = routes, table = tab, ref = nom_ref)
    })
  })

  output$circuits <- renderPlot({
    if (input$go == 0) plot_carte(input$ds) else plot_circuits(results())
  })
  output$tableau <- renderTable({
    t <- results()$table
    data.frame(Algorithme = t$Algorithme, Distance = fmt_num(t$Distance, 2), `Temps (s)` = fmt_sig(t$Temps),
               `Écart (%)` = fmt_num(t$Ecart, 2), `Optimum` = t$Optimum, check.names = FALSE, stringsAsFactors = FALSE)
  })
  output$reference <- renderText(results()$ref)
  output$g_temps <- renderPlot(plot_test_temps(results()))
}

shinyApp(ui, server)
