# 01_setup_python.R — bootstrap a MINIMAL Python env for GPT-2 surprisal ONLY.
# Decision locked: Python is used for nothing else. Embeddings/summaries/SPI = OpenAI API.
# Idempotent: safe to re-run.

if (!requireNamespace("reticulate", quietly = TRUE)) {
  install.packages("reticulate", repos = "https://cloud.r-project.org")
}
library(reticulate)

ENV_NAME <- "ri-nlp"

# 1) Miniconda (idempotent install)
have_miniconda <- tryCatch(dir.exists(miniconda_path()), error = function(e) FALSE)
if (!have_miniconda) {
  message("Installing miniconda ...")
  install_miniconda()
} else {
  message("Miniconda already present at: ", miniconda_path())
}

# 2) Dedicated env with CPU torch + transformers (surprisal only)
envs <- tryCatch(conda_list()$name, error = function(e) character(0))
if (!ENV_NAME %in% envs) {
  message("Creating conda env: ", ENV_NAME)
  conda_create(ENV_NAME, python_version = "3.11")
}
message("Installing numpy/torch/transformers into ", ENV_NAME, " (this is the heavy step) ...")
conda_install(ENV_NAME, packages = c("numpy"))
conda_install(ENV_NAME, packages = c("torch", "transformers"), pip = TRUE)

py <- conda_python(ENV_NAME)
cat("\nPython env ready.\n  interpreter: ", py, "\n", sep = "")
writeLines(py, "cache/python_path.txt")   # so other scripts know which python to call
