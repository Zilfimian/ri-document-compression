
df <- read.csv("../data/processed/final_dataset.csv")

model <- lm(compression_ratio ~ regime + word_count, data=df)
summary(model)
