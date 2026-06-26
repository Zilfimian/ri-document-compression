# measures.R — embedding-based measures + small parsers.

# Lightweight sentence splitter (step-1 prototype; step 2 may swap in quanteda).
split_sentences <- function(text) {
  text <- gsub("\\s+", " ", text)
  parts <- unlist(strsplit(text, "(?<=[.!?])\\s+(?=[A-Z0-9\"'(])", perl = TRUE))
  parts <- trimws(parts)
  parts[nchar(parts) > 0]
}

cosine_sim <- function(a, b) {
  sum(a * b) / (sqrt(sum(a^2)) * sqrt(sum(b^2)))
}

# Mean pairwise cosine similarity across rows of a matrix = semantic concentration.
mean_pairwise_cosine <- function(M) {
  n <- nrow(M)
  if (is.null(n) || n < 2) return(NA_real_)
  Mn <- M / sqrt(rowSums(M^2))
  S  <- Mn %*% t(Mn)
  mean(S[upper.tri(S)])
}

# Robustly pull a JSON value out of an LLM reply (handles ```json fences).
parse_llm_json <- function(txt) {
  txt <- gsub("```json|```", "", txt)
  jsonlite::fromJSON(trimws(txt))
}
