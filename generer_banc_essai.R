# Lance le banc d'essai SANS Shiny sur les 2 jeux de données et écrit resultats/resultats_banc_essai.csv
#   Dans le dossier du projet :  Rscript generer_banc_essai.R      (≈ 3 à 4 min)
source("fonctions.R")
res <- lancer_banc_essai(progres = function(d) cat("...", d, "\n"))
sauver_csv(res)
print(synthese(res), row.names = FALSE)
cat("\nÉcrit :", FICHIER_CSV, "\n")
