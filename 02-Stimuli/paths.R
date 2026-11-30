# Where the large, untracked data lives (subtitle dumps, etc.).
#
# Set RESEARCH_DATA_DIR in a gitignored .Renviron at the project root (copy
# .Renviron.example), e.g.
#   RESEARCH_DATA_DIR="/Volumes/Large Backup Backup/research-data"
# Restart R after editing it. The folder layout is described in the README
# at the top of that folder.
#
# If RESEARCH_DATA_DIR is not set, helpers fall back to the old local folders
# (e.g. 02-Stimuli/open_subs/), so a machine without the shared drive still
# works the way it did before.

research_data_dir <- function() {
  d <- Sys.getenv("RESEARCH_DATA_DIR", unset = "")
  if (!nzchar(d)) return(NULL)
  if (!dir.exists(d)) {
    stop("RESEARCH_DATA_DIR is set to '", d, "' but that folder does not ",
         "exist. Is the external drive connected?", call. = FALSE)
  }
  d
}

# OpenSubtitles2024 monolingual dumps: <root>/<lang_code>/<lang_code>.txt
# (plus the .txt.gz, and chunks/ made by 03_diversity.rmd)
subs_root <- function() {
  d <- research_data_dir()
  if (is.null(d)) "open_subs" else file.path(d, "open_subs")
}

# Shared data folders: item_data/, lab_data/, priming_data/, matched_stimuli/
# data_path("lab_data/Eilola2010.csv") -> <RESEARCH_DATA_DIR>/lab_data/Eilola2010.csv,
# or the old relative path (resolved from this folder) if it isn't set.
data_path <- function(...) {
  d <- research_data_dir()
  if (is.null(d)) file.path(...) else file.path(d, ...)
}

# Processed SPAML data (v1.0.2): spaml_output("item_data/ar_item_data.csv"),
# spaml_output("priming_data/ar_prime_summary.csv"). Files are flat inside
# item_data/, priming_data/, full_data/, participant_data/, trial_data/.
spaml_output <- function(...) data_path("spaml", "data_processing", "output_data", ...)
