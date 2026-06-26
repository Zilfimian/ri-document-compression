
source("../functions/openai_client.R")
source("../functions/prompt_engine.R")
source("../functions/batch_utils.R")

df <- read.csv("../data/processed/sampled.csv")

texts <- df$text
batches <- split_batches(texts, BATCH_SIZE)

out <- list()

for(i in seq_along(batches)){
  batch <- batches[[i]]
  res_batch <- c()

  for(t in batch){
    prompt <- build_prompt(t)
    res_batch <- c(res_batch, call_openai(prompt))
    Sys.sleep(0.5)
  }

  out[[i]] <- res_batch
  cat("batch", i, "done
")
}

df$ai_summary <- unlist(out)

write.csv(df, "../data/processed/ai_output.csv", row.names=FALSE)
