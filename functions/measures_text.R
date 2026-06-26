# measures_text.R — base-R text measures (no heavy deps).
# word/sentence counts, gzip redundancy, Flesch-Kincaid grade, MTLD.
# FK syllables use a vowel-group heuristic; MTLD follows McCarthy & Jarvis (2010).
# Swap in quanteda.textstats for canonical values in the final paper if desired.

n_words <- function(text) lengths(gregexpr("\\S+", text))

n_sentences <- function(text) {
  parts <- unlist(strsplit(text, "(?<=[.!?])\\s+(?=[A-Z0-9\"'(])", perl = TRUE))
  max(length(parts), 1L)
}

# gzip compression ratio = compressed / raw bytes (LOWER = more redundant)
gzip_ratio <- function(text) {
  raw <- charToRaw(enc2utf8(text))
  if (length(raw) == 0) return(NA_real_)
  length(memCompress(raw, "gzip")) / length(raw)
}

# crude syllable count: vowel groups per word, floor 1
.syllables <- function(words) {
  w <- tolower(words)
  w <- sub("e$", "", w)                         # drop common silent final 'e'
  m <- gregexpr("[aeiouy]+", w)
  pmax(vapply(m, function(x) if (x[1] == -1L) 1L else length(x), integer(1)), 1L)
}

flesch_kincaid <- function(text) {
  words <- unlist(regmatches(text, gregexpr("[A-Za-z]+", text)))
  nw <- length(words); if (nw == 0L) return(NA_real_)
  ns  <- n_sentences(text)
  syl <- sum(.syllables(words))
  0.39 * (nw / ns) + 11.8 * (syl / nw) - 15.59
}

# one MTLD factor-count pass (env-based -> O(n), handles long docs)
.mtld_pass <- function(tokens, ttr_thr = 0.72) {
  factors <- 0; n <- 0L; types <- 0L
  seen <- new.env(hash = TRUE, parent = emptyenv())
  for (t in tokens) {
    n <- n + 1L
    if (is.null(seen[[t]])) { assign(t, TRUE, envir = seen); types <- types + 1L }
    if (types / n <= ttr_thr) {
      factors <- factors + 1; n <- 0L; types <- 0L
      seen <- new.env(hash = TRUE, parent = emptyenv())
    }
  }
  if (n > 0L) factors <- factors + (1 - types / n) / (1 - ttr_thr)
  if (factors == 0) return(NA_real_)
  length(tokens) / factors
}

mtld <- function(text) {
  toks <- tolower(unlist(regmatches(text, gregexpr("[A-Za-z']+", text))))
  if (length(toks) < 50L) return(NA_real_)       # MTLD unstable on very short text
  mean(c(.mtld_pass(toks), .mtld_pass(rev(toks))))
}
