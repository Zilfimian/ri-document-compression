l <- readRDS("cache/measures_cache.rds")
show_type <- function(tp, n = 2) {
  got <- 0
  for (r in l) {
    s <- r[["summary"]]
    if (isTRUE(r[["type"]] == tp) && !is.null(s) && !is.na(s)) {
      got <- got + 1
      cat("\n=====", toupper(tp), "#", got, "| words:", r[["sum_words"]], "=====\n")
      cat(r[["doc_id"]], "\n\n", s, "\n")
      if (got >= n) break
    }
  }
}
show_type("crypto")
show_type("mda")
show_type("central_bank")
