# 30_analysis.R — STARTER analysis on measures.csv (run after 20_measure_corpus.R).
# Builds ICI (PCA), SNR, runs H1-H4, saves figures to output/. Base R + dplyr.
# This is a scaffold: refine sign conventions, clustered SEs (sandwich), etc. for the paper.

source("scripts/00_config.R")

m <- read.csv(file.path(PATHS$processed, "measures.csv"), stringsAsFactors = FALSE)
dir.create(PATHS$output, showWarnings = FALSE)
z <- function(x) as.numeric(scale(x))

# ---- 1) ICI = PC1 of standardized ORIGINAL cost dimensions ----
# Cost dims: readability (FK), info density (surprisal), redundancy (gzip),
# lexical diversity (MTLD), semantic concentration. (Report components too.)
cost <- c("fk", "surprisal", "gzip", "mtld", "concentration")
orig_cols <- paste0("orig_", cost)
sum_cols  <- paste0("sum_",  cost)

cc <- complete.cases(m[, orig_cols])
pca <- prcomp(scale(m[cc, orig_cols]), center = FALSE, scale. = FALSE)
cat("ICI PCA loadings (PC1):\n"); print(round(pca$rotation[, 1], 3))
cat("Variance explained PC1:", round(summary(pca)$importance[2, 1], 3), "\n")

# project both versions onto the original-PCA space (same center/scale + loadings)
ctr <- attr(scale(m[cc, orig_cols]), "scaled:center")
scl <- attr(scale(m[cc, orig_cols]), "scaled:scale")
proj <- function(M) as.numeric(scale(M, center = ctr, scale = scl) %*% pca$rotation[, 1])
m$ICI_orig <- NA; m$ICI_sum <- NA
m$ICI_orig[cc] <- proj(m[cc, orig_cols])
m$ICI_sum[cc]  <- proj(setNames(m[cc, sum_cols], orig_cols))
m$dICI <- m$ICI_sum - m$ICI_orig                      # summary - original

# ---- 2) SNR = z(concentration) / z(redundancy) on originals ----
m$SNR <- z(m$orig_concentration) / z(m$orig_gzip)
m$dlogwords <- log(m$sum_words) - log(m$orig_words)   # length control

# ---- 3) H1: do summaries reduce ICI? (paired, length-controlled) ----
cat("\n== H1: ICI change (summary - original) ==\n")
print(t.test(m$ICI_sum, m$ICI_orig, paired = TRUE))
print(summary(lm(dICI ~ dlogwords, data = m)))        # controlling for length change

# ---- 4) H2: does ICI change differ by document TYPE? ----
cat("\n== H2: dICI by type ==\n")
print(summary(lm(dICI ~ type, data = m)))
print(aggregate(dICI ~ type, data = m, FUN = function(x) round(mean(x, na.rm = TRUE), 3)))

# ---- 5) H4: does ICI change depend on CONTINUOUS SNR? ----
cat("\n== H4: dICI ~ SNR (+ length) ==\n")
print(summary(lm(dICI ~ SNR + dlogwords, data = m)))

# ---- 6) H3: efficiency trade-off (compression vs ILI vs SPI) ----
cat("\n== H3: correlations among compression, ILI, SPI ==\n")
print(round(cor(m[, c("compression", "ILI", "SPI")], use = "pairwise.complete.obs"), 3))

# ---- figures ----
png(file.path(PATHS$output, "h2_dICI_by_type.png"), 900, 600)
boxplot(dICI ~ type, data = m, main = "H2: ICI change by document type",
        ylab = "ICI(summary) - ICI(original)", col = "#cfe3f4")
abline(h = 0, lty = 2); dev.off()

png(file.path(PATHS$output, "h4_dICI_vs_SNR.png"), 900, 600)
plot(m$SNR, m$dICI, pch = 19, col = "#3a6ea5", xlab = "SNR (z-concentration / z-redundancy)",
     ylab = "dICI", main = "H4: ICI change vs SNR"); abline(lm(dICI ~ SNR, data = m), col = "red"); dev.off()

png(file.path(PATHS$output, "h3_ILI_vs_SPI.png"), 900, 600)
plot(m$ILI, m$SPI, pch = 19, col = "#2e8b57", xlab = "ILI (semantic change)",
     ylab = "SPI (signal preservation)", main = "H3: ILI vs SPI (efficient vs destructive)")
dev.off()

write.csv(m, file.path(PATHS$processed, "measures_with_indices.csv"), row.names = FALSE)
cat("\nWrote measures_with_indices.csv + figures to output/\n")
