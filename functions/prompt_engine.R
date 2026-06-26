# prompt_engine.R — fixed, validated prompts (the "treatment" + SPI).
# Core design: 2 summary cells (neutral vs investor) x length {150 core, 80 robust}.

build_prompt <- function(text, frame = c("neutral", "investor"),
                         max_words = 150) {
  frame <- match.arg(frame)
  task <- switch(frame,
    neutral  = "produce a neutral, faithful summary",
    investor = "produce a summary focused on what an investor would find decision-relevant"
  )
  paste0(
    "You are compressing text for a Rational Inattention economics study.\n",
    "Task: ", task, ".\n",
    "Max length: ", max_words, " words.\n",
    "Preserve all decision-relevant information.\n",
    "Do not add interpretation or facts not present in the source.\n\n",
    "TEXT:\n", text
  )
}

# SPI step 1: extract K decision-relevant facts from the ORIGINAL.
build_spi_extract_prompt <- function(text, k = 10) {
  paste0(
    "Extract the ", k, " most decision-relevant facts from the text below.\n",
    "Return ONLY a JSON array of ", k, " short factual strings. No commentary.\n\n",
    "TEXT:\n", text
  )
}

# SPI step 2: verify whether each extracted fact is supported by the SUMMARY.
build_spi_verify_prompt <- function(summary, facts) {
  facts_json <- jsonlite::toJSON(as.list(as.character(facts)), auto_unbox = TRUE)
  paste0(
    "For each fact, decide if it is SUPPORTED by the summary ",
    "(stated explicitly or by clear entailment).\n",
    "Return ONLY a JSON array of booleans, same order and length as the facts.\n\n",
    "SUMMARY:\n", summary, "\n\n",
    "FACTS (JSON):\n", facts_json
  )
}
