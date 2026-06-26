# 10_prototype.R — END-TO-END prototype on ONE document (Build step 1).
# Surprisal (Python GPT-2) + sentence embeddings (OpenAI) + summary + SPI + ILI.
# Re-runnable & cache-aware: caches the sample doc and the OpenAI artifacts; fills in
# surprisal once the Python env is ready. Run from project ROOT.

source("scripts/00_config.R")
source("functions/openai_client.R")
source("functions/prompt_engine.R")
source("functions/measures.R")
source("functions/spi.R")

raw_path <- file.path(PATHS$raw, "sample_fomc.txt")
art_file <- file.path(PATHS$cache, "prototype_openai.rds")

# --- 1) ensure ONE sample document (FOMC statement = signal-dense type) ---
if (!file.exists(raw_path)) {
  url <- "https://www.federalreserve.gov/newsevents/pressreleases/monetary20240918a.htm"
  message("Fetching sample doc: ", url)
  html <- xml2::read_html(httr::content(httr::GET(url), "text", encoding = "UTF-8"))
  ps <- trimws(xml2::xml_text(xml2::xml_find_all(html, "//p")))
  ps <- ps[nchar(ps) > 60]                       # drop nav / boilerplate
  writeLines(paste(ps, collapse = "\n\n"), raw_path, useBytes = TRUE)
}
original <- paste(readLines(raw_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
cat("Sample doc chars:", nchar(original), " words:", str_count(original, "\\S+"), "\n")

# --- 2-5) OpenAI block (summary + concentration + ILI + SPI); cached after first run ---
if (file.exists(art_file)) {
  message("Loading cached OpenAI artifacts (not recomputing).")
  art <- readRDS(art_file)
} else {
  message("Confirming OpenAI chat API (neutral 150w summary) ...")
  summary <- call_openai(build_prompt(original, frame = "neutral", max_words = TARGET_WORDS))

  message("Confirming OpenAI embeddings API (sentence concentration + ILI) ...")
  sents_orig <- split_sentences(original)
  concentration_orig <- mean_pairwise_cosine(embed_openai(sents_orig))
  sents_sum <- split_sentences(summary)
  concentration_sum <- if (length(sents_sum) >= 2) mean_pairwise_cosine(embed_openai(sents_sum)) else NA_real_
  doc_emb <- embed_openai(c(original, summary))
  ILI <- 1 - cosine_sim(doc_emb[1, ], doc_emb[2, ])

  message("Confirming SPI (extract facts -> verify retention) ...")
  spi <- compute_spi(original, summary, k = 10)

  art <- list(
    summary = summary, orig_words = str_count(original, "\\S+"),
    sum_words = str_count(summary, "\\S+"), orig_sentences = length(sents_orig),
    concentration_orig = concentration_orig, concentration_sum = concentration_sum,
    ILI = ILI, spi = spi
  )
  saveRDS(art, art_file)
}

# --- 6) surprisal via Python GPT-2 (only if env ready) ---
surprisal_nats <- NA_real_; perplexity <- NA_real_
pp_file <- "cache/python_path.txt"
if (file.exists(pp_file)) {
  py <- readLines(pp_file, warn = FALSE)[1]
  out_csv <- "cache/surprisal_orig.csv"
  message("Computing GPT-2 surprisal via: ", py)
  system2(py, c("python/surprisal.py", shQuote(raw_path), shQuote(out_csv), "sample_fomc"))
  if (file.exists(out_csv)) {
    s <- read.csv(out_csv)
    surprisal_nats <- s$mean_surprisal_nats[1]; perplexity <- s$perplexity[1]
  }
} else {
  message("Python env not ready yet; surprisal = NA. Re-run after 01_setup_python.R completes.")
}

# --- 7) assemble + cache the prototype measures ---
res <- data.frame(
  doc_id = "sample_fomc", type = "central_bank",
  orig_words = art$orig_words, sum_words = art$sum_words,
  orig_sentences = art$orig_sentences,
  concentration_orig = art$concentration_orig,
  concentration_sum  = art$concentration_sum,
  ILI = art$ILI, spi = art$spi$spi, spi_k = art$spi$k,
  surprisal_nats = surprisal_nats, perplexity = perplexity
)
write.csv(res, file.path(PATHS$processed, "prototype_measures.csv"), row.names = FALSE)
print(res)
