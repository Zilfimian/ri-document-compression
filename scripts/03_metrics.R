
library(stringr)

df <- read.csv("../data/processed/ai_output.csv")

df$word_count <- str_count(df$text, "\\S+")
df$ai_word_count <- str_count(df$ai_summary, "\\S+")
df$compression_ratio <- df$ai_word_count / df$word_count

write.csv(df, "../data/processed/final_dataset.csv", row.names=FALSE)
