# 00_config.R — global config. Source this FIRST in every script.
# Run scripts from the project ROOT (the .Rproj sets this).
# Secrets live in .Renviron (gitignored); NEVER hardcode the key here.

OPENAI_API_KEY <- Sys.getenv("OPENAI_API_KEY")
if (!nzchar(OPENAI_API_KEY)) {
  stop("OPENAI_API_KEY not found. Add it to .Renviron at the project root and restart R.")
}

suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
  library(dplyr)
  library(purrr)
  library(stringr)
})

# ---- Locked treatment (pinned snapshots for reproducibility) ----
MODEL        <- "gpt-4o-mini-2024-07-18"  # summarization + SPI; held constant for the whole study
EMBED_MODEL  <- "text-embedding-3-small"  # embeddings: concentration + original-summary similarity

# ---- Study parameters (locked) ----
N_PER_TYPE   <- 100   # documents per corpus type
TARGET_WORDS <- 150   # core summary length
ROBUST_WORDS <- 80    # robustness summary length
BATCH_SIZE   <- 20

# ---- Paths (project-root relative) ----
PATHS <- list(
  raw       = "data/raw",
  processed = "data/processed",
  output    = "output",
  cache     = "cache",
  python    = "python"
)
