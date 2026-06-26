# spi.R — Signal Preservation Index (AI-assisted).
# Extract K decision-relevant facts from the ORIGINAL, then verify retention in the SUMMARY.
compute_spi <- function(original, summary, k = 10) {
  facts   <- as.character(parse_llm_json(call_openai(build_spi_extract_prompt(original, k = k))))
  verdict <- as.logical(parse_llm_json(call_openai(build_spi_verify_prompt(summary, facts))))
  list(
    facts     = facts,
    supported = verdict,
    spi       = mean(verdict, na.rm = TRUE),
    k         = length(facts)
  )
}
