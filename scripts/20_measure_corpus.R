# 20_measure_corpus.R — compute ALL measures over corpus.csv -> data/processed/measures.csv
# (the structured store for PCA / regressions / viz). Run from project ROOT.
#
# Per measure (original AND neutral-150w summary): words, sentences, Flesch-Kincaid,
# MTLD, gzip redundancy, semantic concentration, GPT-2 surprisal/perplexity.
# Plus doc-level: ILI, SPI, compression.
#
# HEAVY + uses the OpenAI API and local GPT-2. RESUMABLE: per-doc results are cached in
# cache/measures_cache.rds and surprisal in cache/surprisal.csv, so a re-run continues
# where it stopped. Do NOT re-run from scratch casually.

source("scripts/00_config.R")
source("functions/openai_client.R")
source("functions/prompt_engine.R")
source("functions/measures.R")
source("functions/measures_text.R")
source("functions/spi.R")

`%||%` <- function(a, b) if (is.null(a)) b else a
gv <- function(r, k) { v <- r[[k]]; if (is.null(v) || length(v) == 0) NA else v }

corpus_path <- file.path(PATHS$processed, "corpus.csv")
if (!file.exists(corpus_path)) stop("corpus.csv not found — run scripts/05_ingest_corpus.R first.")
corpus <- read.csv(corpus_path, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
cat("Corpus:", nrow(corpus), "docs\n"); print(table(corpus$type))

cache_file <- file.path(PATHS$cache, "measures_cache.rds")
cacheL <- if (file.exists(cache_file)) readRDS(cache_file) else list()

text_block <- function(txt, p) setNames(
  list(n_words(txt), n_sentences(txt), flesch_kincaid(txt), mtld(txt), gzip_ratio(txt)),
  paste0(p, c("_words", "_sentences", "_fk", "_mtld", "_gzip")))

# ---- Stage A: per-doc summary + text/embedding/SPI measures (resumable) ----
for (i in seq_len(nrow(corpus))) {
  id <- corpus$doc_id[i]
  if (!is.null(cacheL[[id]])) next
  orig <- substr(corpus$text[i], 1, 120000)   # cap giant docs (~22k words) for speed/cost
  # whole-doc guard: any error -> store a stub (marked done -> skipped, never crashes/loops)
  rec <- tryCatch({
    rec <- list(doc_id = id, type = corpus$type[i],
                source = if ("source" %in% names(corpus)) corpus$source[i] else NA,
                date   = if ("date"   %in% names(corpus)) corpus$date[i]   else NA)

    summ <- tryCatch(call_openai(build_prompt(orig, "neutral", TARGET_WORDS)),
                     error = function(e) NA_character_)
    rec$summary <- summ
    rec <- c(rec, tryCatch(text_block(orig, "orig"), error = function(e) NULL))
    if (!is.na(summ)) rec <- c(rec, tryCatch(text_block(summ, "sum"), error = function(e) NULL))

    # embeddings -> concentration (orig, summary) + centroids -> ILI
    eo <- tryCatch(embed_openai(split_sentences(orig)), error = function(e) NULL)
    if (!is.null(eo)) {
      rec$orig_concentration <- mean_pairwise_cosine(eo)
      co <- colMeans(eo)
      if (!is.na(summ)) {
        es <- tryCatch(embed_openai(split_sentences(summ)), error = function(e) NULL)
        if (!is.null(es)) {
          rec$sum_concentration <- mean_pairwise_cosine(es)
          rec$ILI <- 1 - cosine_sim(co, colMeans(es))
        }
      }
    }
    if (!is.na(summ)) {
      sp <- tryCatch(compute_spi(orig, summ, k = 10), error = function(e) NULL)
      if (!is.null(sp)) { rec$SPI <- sp$spi; rec$SPI_k <- sp$k }
      rec$compression <- gv(rec, "sum_words") / gv(rec, "orig_words")
    }
    rec
  }, error = function(e) {
    cat(sprintf("  [SKIPPED doc %d: %s]\n", i, conditionMessage(e)))
    list(doc_id = id, type = corpus$type[i],
         source = if ("source" %in% names(corpus)) corpus$source[i] else NA,
         date   = if ("date"   %in% names(corpus)) corpus$date[i]   else NA,
         failed = TRUE)
  })

  cacheL[[id]] <- rec
  saveRDS(cacheL, cache_file)                     # checkpoint after every doc
  cat(sprintf("[%d/%d] %s\n", i, nrow(corpus), id))
}

# ---- Stage B: surprisal (batched Python, model loaded once, resumable) ----
sur_in  <- file.path(PATHS$cache, "surprisal_in.csv")
sur_out <- file.path(PATHS$cache, "surprisal.csv")
ids <- character(); txts <- character()
for (id in names(cacheL)) {
  r <- cacheL[[id]]
  ids  <- c(ids,  paste0(id, "||orig"))
  txts <- c(txts, corpus$text[match(id, corpus$doc_id)])
  s <- gv(r, "summary")
  if (!is.na(s)) { ids <- c(ids, paste0(id, "||sum")); txts <- c(txts, s) }
}
write.csv(data.frame(id = ids, text = txts), sur_in, row.names = FALSE, fileEncoding = "UTF-8")
py <- readLines(file.path(PATHS$cache, "python_path.txt"), warn = FALSE)[1]
cat("Running batched surprisal via:", py, "\n")
system2(py, c("python/surprisal_batch.py", shQuote(sur_in), shQuote(sur_out)))
sur <- if (file.exists(sur_out)) read.csv(sur_out, stringsAsFactors = FALSE) else
  data.frame(id = character(), mean_surprisal_nats = numeric(), perplexity = numeric())
gsur <- function(id, ver, col) {
  v <- sur[[col]][sur$id == paste0(id, "||", ver)]; if (length(v)) v[1] else NA_real_
}

# ---- Stage C: assemble wide measures.csv ----
measures <- do.call(rbind, lapply(names(cacheL), function(id) {
  r <- cacheL[[id]]
  data.frame(
    doc_id = id, type = gv(r, "type"), source = gv(r, "source"), date = gv(r, "date"),
    orig_words = gv(r, "orig_words"), sum_words = gv(r, "sum_words"),
    orig_sentences = gv(r, "orig_sentences"), sum_sentences = gv(r, "sum_sentences"),
    orig_fk = gv(r, "orig_fk"), sum_fk = gv(r, "sum_fk"),
    orig_mtld = gv(r, "orig_mtld"), sum_mtld = gv(r, "sum_mtld"),
    orig_gzip = gv(r, "orig_gzip"), sum_gzip = gv(r, "sum_gzip"),
    orig_concentration = gv(r, "orig_concentration"), sum_concentration = gv(r, "sum_concentration"),
    orig_surprisal = gsur(id, "orig", "mean_surprisal_nats"), sum_surprisal = gsur(id, "sum", "mean_surprisal_nats"),
    orig_perplexity = gsur(id, "orig", "perplexity"), sum_perplexity = gsur(id, "sum", "perplexity"),
    ILI = gv(r, "ILI"), SPI = gv(r, "SPI"), compression = gv(r, "compression"),
    summary = gv(r, "summary"),
    stringsAsFactors = FALSE)
}))
out <- file.path(PATHS$processed, "measures.csv")
write.csv(measures, out, row.names = FALSE, fileEncoding = "UTF-8")
cat("Wrote", out, "-", nrow(measures), "docs x", ncol(measures), "cols\n")
print(table(measures$type))
