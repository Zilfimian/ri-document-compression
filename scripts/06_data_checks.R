# 06_data_checks.R — validate corpus.csv BEFORE spending API budget.
# Balance, length distribution per type, Excel-truncation, cleaning/boilerplate, dupes.
# Run from project ROOT.

source("scripts/00_config.R")
m <- read.csv(file.path(PATHS$processed, "corpus.csv"),
              stringsAsFactors = FALSE, fileEncoding = "UTF-8")
m$nchar <- nchar(m$text)
m$nword <- str_count(m$text, "\\S+")

cat("== Balance (docs per type) ==\n"); print(table(m$type))

q <- function(x) round(quantile(x, c(0, .25, .5, .75, 1)))
cat("\n== Length (WORDS) by type: min q25 median q75 max ==\n")
print(do.call(rbind, by(m$nword, m$type, q)))
cat("\n== Length (CHARS) by type ==\n")
print(do.call(rbind, by(m$nchar, m$type, q)))

cat("\n== Excel-truncation check (cell cap = 32,767) ==\n")
sus <- m[m$nchar >= 32750 & m$nchar <= 32790, c("doc_id", "type", "nchar")]
cat("docs with nchar in [32750,32790] (truncation signature):", nrow(sus), "\n")
if (nrow(sus)) print(sus)
cat("docs with nchar > 32767 (OK = full text preserved, NOT capped):", sum(m$nchar > 32767), "\n")

cat("\n== Cleaning / boilerplate flags (docs matching, by type) ==\n")
flag <- function(label, pat) {
  cat(label, ":\n"); print(tapply(grepl(pat, m$text, perl = TRUE), m$type, sum)); cat("\n")
}
flag("breadcrumb 'Home >'",            "Home >")
flag("attendance roster 'Present:'",   "\\bPresent\\s*:")
flag("replacement char U+FFFD",        "�")
flag("MD&A item-leak 'Item 8 Financial'", "[Ii]tem\\s*8\\.?\\s*[Ff]inancial")

cat("== Duplicates ==\n")
cat("dup doc_id:", sum(duplicated(m$doc_id)), "| dup text:", sum(duplicated(m$text)), "\n")

cat("\n== Very short docs (<300 words) by type ==\n")
print(table(m$type[m$nword < 300]))
