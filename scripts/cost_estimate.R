# cost_estimate.R — estimate OpenAI cost of 20_measure_corpus.R from corpus tokens.
m <- read.csv("data/processed/corpus.csv", stringsAsFactors = FALSE, fileEncoding = "UTF-8")
m$tok <- nchar(m$text) / 4                         # ~4 chars per token

by_type <- do.call(rbind, by(m, m$type, function(d)
  data.frame(type = d$type[1], n = nrow(d),
             mean_tok = round(mean(d$tok)), sum_tok = round(sum(d$tok)))))
print(by_type, row.names = FALSE)

mt <- tapply(m$tok, m$type, mean)                  # per-doc mean tokens by type
T  <- as.numeric(mt["central_bank"] * 148 + mt["mda"] * 100 + mt["crypto"] * 100)  # scale crypto to 100
N  <- 348
cat(sprintf("\nProjected total ORIGINAL tokens (348 docs): %.2f M\n", T / 1e6))

IN <- 0.15; OUT <- 0.60; EMB <- 0.02               # USD per 1M tokens (gpt-4o-mini, emb-3-small)
chat_in  <- 2 * T + 500 * N                        # summary + SPI-extract each send full original
chat_out <- 450 * N                                # ~150w summary + facts + booleans
emb_tok  <- T + 200 * N                            # orig sentences (~full doc) + summary sentences

c_in  <- chat_in  / 1e6 * IN
c_out <- chat_out / 1e6 * OUT
c_emb <- emb_tok  / 1e6 * EMB
cat(sprintf("chat input : %.2fM tok -> $%.2f\n", chat_in / 1e6, c_in))
cat(sprintf("chat output: %.2fM tok -> $%.2f\n", chat_out / 1e6, c_out))
cat(sprintf("embeddings : %.2fM tok -> $%.2f\n", emb_tok / 1e6, c_emb))
cat(sprintf("TOTAL (neutral 150w core only): $%.2f\n", c_in + c_out + c_emb))
cat(sprintf("Full 2x2 later (neutral+investor x 150/80, ~4x chat): ~$%.2f\n",
            (c_in + c_out) * 4 + c_emb))
