# Stopping rule and maximum sample size for the rating tasks.
# Run from 05-Power/: Rscript --no-init-file scripts/stopping_rules.R
# Writes stopping_rules.csv.
#
# se_cutoff: for each dataset, the 4th decile of the item standard errors
#   (reported SD / sqrt(raters per item)), put on our 1-9 scale, then the median
#   across datasets. Age of acquisition is in years, so only datasets that rated
#   it in years are used, without rescaling.
# max_n: median across datasets of the corrected sample size at 95% precision,
#   from the saved refined simulations.

data_dir <- "../../../SPAML/todo_semanticprimeR/datasets/completed"
jobs <- read.csv("power_job_list.csv")
jobs$n <- suppressWarnings(as.numeric(jobs$n_per_item))
jobs <- jobs[!is.na(jobs$n), ]

# The job list holds the lowest and highest item means, not the ends of the
# rating scale, so the scale width is worked out from them. NA = rated in years.
scale_width <- function(lo, hi, variable) {
  if (lo < -1) return(6)                        # -3 to 3
  if (hi > 150) return(600)                     # 100 to 700
  if (variable == "aoa" && hi > 9.05) return(NA)
  if (hi > 20) return(100)                      # 0 to 100
  if (hi < 2) return(-1)                        # unclear scale, left out
  c(5, 7, 9)[which(hi <= c(5, 7, 9) + 0.05)[1]] - 1
}

one_cutoff <- function(i) {
  job <- jobs[i, ]
  path <- file.path(data_dir, job$dataset)
  if (!file.exists(path)) return(NULL)
  sds <- suppressWarnings(as.numeric(
    read.csv(path, check.names = FALSE)[[job$sd_column]]))
  se <- unname(quantile(sds, 0.4, na.rm = TRUE)) / sqrt(job$n)
  width <- scale_width(job$min_score, job$max_score, job$variable)
  if (isTRUE(width == -1)) return(NULL)
  if (job$variable == "aoa") {
    if (!is.na(width)) return(NULL)             # only the years datasets
  } else {
    se <- se * 8 / width
  }
  data.frame(variable = job$variable, se = se)
}
cutoffs <- do.call(rbind, lapply(seq_len(nrow(jobs)), one_cutoff))

max_n <- function(variable) {
  files <- list.files(file.path("simulations", variable, "refined"),
                      "\\.rds$", full.names = TRUE)
  files <- files[!grepl("manifest", files)]
  # six rows per run, in the order 70, 75, 80, 85, 90, 95
  n95 <- vapply(files, function(f) readRDS(f)$overall_power$corrected_sample_size[6], numeric(1))
  ceiling(median(n95, na.rm = TRUE))
}

variables <- c("aoa", "arousal", "concrete", "familiar", "imagine", "valence")
out <- data.frame(
  variable  = variables,
  se_cutoff = vapply(variables, function(v) round(median(cutoffs$se[cutoffs$variable == v], na.rm = TRUE), 2), numeric(1)),
  datasets  = vapply(variables, function(v) sum(cutoffs$variable == v & !is.na(cutoffs$se)), integer(1)),
  max_n     = vapply(variables, max_n, numeric(1))
)
write.csv(out, "stopping_rules.csv", row.names = FALSE)
print(out, row.names = FALSE)
