# check_progress.R — show Stage 1 (summaries/measures) and Stage 2 (surprisal) progress.
f <- "cache/measures_cache.rds"
if (!file.exists(f)) { cat("no cache yet\n"); quit(save = "no") }
L <- tryCatch(readRDS(f), error = function(e) NULL)
if (is.null(L)) { cat("cache mid-write, try again\n"); quit(save = "no") }

n_total <- 343
has <- function(k) sum(vapply(L, function(r) {
  v <- r[[k]]; !is.null(v) && length(v) && !all(is.na(v)) && (!is.character(v) || nzchar(v))
}, logical(1)))
n_summ <- has("summary")

cat("==== STAGE 1: summaries + measures ====\n")
cat(sprintf("docs cached: %d / %d\n", length(L), n_total))
cat(sprintf("populated -> summary:%d  concentration:%d  ILI:%d  SPI:%d\n",
            n_summ, has("orig_concentration"), has("ILI"), has("SPI")))

cat("\n==== STAGE 2: GPT-2 surprisal ====\n")
expected <- if (file.exists("cache/surprisal_in.csv"))
  nrow(read.csv("cache/surprisal_in.csv")) else (length(L) + n_summ)
done <- if (file.exists("cache/surprisal.csv")) nrow(read.csv("cache/surprisal.csv")) else 0
pct <- if (expected > 0) round(100 * done / expected) else 0
cat(sprintf("surprisal: %d / %d  (%d%%)\n", done, expected, pct))

cat("\n==== FINAL ====\n")
cat(if (file.exists("data/processed/measures.csv")) "measures.csv WRITTEN -> DONE\n"
    else "measures.csv not yet (finishes after Stage 2)\n")
