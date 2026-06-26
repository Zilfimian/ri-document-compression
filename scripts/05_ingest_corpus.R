# 05_ingest_corpus.R — combine per-type scraper CSVs (+ any loose .txt/.pdf)
# into ONE tidy corpus.csv. `type` = subfolder name (legal | central_bank);
# the scraper's own label (e.g. "fomc_statement") is kept as `source`.
# Each scraper CSV must have a `text` column; `doc_id`/`date` are used if present.
# Run from project ROOT.

source("scripts/00_config.R")

#VALID_TYPES <- c("legal", "central_bank", "mda", "crypto")
VALID_TYPES <- c( "central_bank", "mda", "crypto")

# ---- read one scraper CSV -> standardized rows ----
read_csv_docs <- function(path, type) {
  df <- tryCatch(
    read.csv(path, stringsAsFactors = FALSE, fileEncoding = "UTF-8-BOM"),
    error = function(e) read.csv(path, stringsAsFactors = FALSE)
  )
  names(df) <- tolower(names(df))
  if (!"text" %in% names(df)) { warning("No 'text' column in ", path); return(NULL) }
  base <- tools::file_path_sans_ext(basename(path))
  data.frame(
    doc_id      = if ("doc_id" %in% names(df)) as.character(df$doc_id) else paste(base, seq_len(nrow(df)), sep = "_"),
    type        = type,
    source      = if ("type" %in% names(df)) as.character(df$type) else NA_character_,
    date        = if ("date" %in% names(df)) as.character(df$date) else NA_character_,
    source_file = basename(path),
    text        = as.character(df$text),
    stringsAsFactors = FALSE
  )
}

# ---- read one loose .txt/.pdf file -> one row ----
read_file_doc <- function(path, type) {
  ext <- tolower(tools::file_ext(path))
  txt <- if (ext == "txt") {
    paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  } else if (ext == "pdf") {
    if (!requireNamespace("pdftools", quietly = TRUE)) stop("Install pdftools for PDFs.")
    paste(pdftools::pdf_text(path), collapse = "\n")
  } else return(NULL)
  data.frame(
    doc_id = paste(type, tools::file_path_sans_ext(basename(path)), sep = "_"),
    type = type, source = NA_character_, date = NA_character_,
    source_file = basename(path), text = txt, stringsAsFactors = FALSE
  )
}

type_dirs <- list.dirs(PATHS$raw, recursive = FALSE)
type_dirs <- type_dirs[basename(type_dirs) %in% VALID_TYPES]

parts <- list()
for (d in type_dirs) {
  type <- basename(d)
  for (f in list.files(d, pattern = "\\.csv$",       full.names = TRUE, ignore.case = TRUE))
    parts[[length(parts) + 1]] <- read_csv_docs(f, type)
  for (f in list.files(d, pattern = "\\.(txt|pdf)$", full.names = TRUE, ignore.case = TRUE))
    parts[[length(parts) + 1]] <- read_file_doc(f, type)
}

corpus <- if (length(parts)) do.call(rbind, parts) else
  data.frame(doc_id = character(), type = character(), source = character(),
             date = character(), source_file = character(), text = character())

# ---- clean + finalize ----
MIN_WORDS <- 300                                       # drop failed extractions / stubs
corpus$text <- gsub("�", "", corpus$text)         # drop replacement chars
corpus$text <- gsub("[[:space:]]+", " ", trimws(corpus$text))
corpus <- corpus[nzchar(corpus$text), ]
corpus <- corpus[!duplicated(corpus$doc_id), ]
corpus$n_words <- str_count(corpus$text, "\\S+")
corpus <- corpus[corpus$n_words >= MIN_WORDS, ]        # drop too-short docs
corpus <- corpus[, c("doc_id", "type", "source", "date", "source_file", "n_words", "text")]

cat("Ingested", nrow(corpus), "documents.\n")
if (nrow(corpus)) print(table(corpus$type))
write.csv(corpus, file.path(PATHS$processed, "corpus.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")
cat("Wrote ", file.path(PATHS$processed, "corpus.csv"), "\n", sep = "")
