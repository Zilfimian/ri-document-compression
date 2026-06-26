# openai_client.R — minimal OpenAI client (chat + embeddings) with retry/backoff.
# Requires MODEL / EMBED_MODEL and OPENAI_API_KEY (see scripts/00_config.R).

# ---- Chat completion -> returns assistant text ----
call_openai <- function(prompt, model = MODEL, temperature = 0.2,
                        system = NULL, max_retries = 4) {
  api_key <- Sys.getenv("OPENAI_API_KEY")
  msgs <- list()
  if (!is.null(system)) msgs <- c(msgs, list(list(role = "system", content = system)))
  msgs <- c(msgs, list(list(role = "user", content = prompt)))

  body <- jsonlite::toJSON(list(
    model = model, messages = msgs, temperature = temperature
  ), auto_unbox = TRUE)

  for (attempt in seq_len(max_retries)) {
    res <- tryCatch(httr::POST(
      url = "https://api.openai.com/v1/chat/completions",
      httr::add_headers(Authorization = paste("Bearer", api_key),
                        "Content-Type" = "application/json"),
      body = body, encode = "raw", httr::timeout(120)
    ), error = function(e) e)

    if (!inherits(res, "error") && httr::status_code(res) == 200) {
      parsed <- httr::content(res, "parsed", encoding = "UTF-8")
      return(parsed$choices[[1]]$message$content)
    }
    code <- if (inherits(res, "error")) NA_integer_ else httr::status_code(res)
    if (!is.na(code) && code %in% c(400, 401, 403)) {
      stop("OpenAI chat error ", code, ": ", httr::content(res, "text", encoding = "UTF-8"))
    }
    Sys.sleep(2 ^ attempt)  # backoff on rate limit / transient
  }
  stop("OpenAI chat failed after ", max_retries, " attempts.")
}

# ---- Embeddings -> returns numeric matrix (n_texts x d) ----
embed_openai <- function(texts, model = EMBED_MODEL, max_retries = 4) {
  api_key <- Sys.getenv("OPENAI_API_KEY")
  texts <- as.character(texts)
  # force input to a JSON array even when length 1
  input_json <- jsonlite::toJSON(as.list(texts), auto_unbox = TRUE)
  body <- sprintf('{"model":"%s","input":%s}', model, input_json)

  for (attempt in seq_len(max_retries)) {
    res <- tryCatch(httr::POST(
      url = "https://api.openai.com/v1/embeddings",
      httr::add_headers(Authorization = paste("Bearer", api_key),
                        "Content-Type" = "application/json"),
      body = body, encode = "raw", httr::timeout(120)
    ), error = function(e) e)

    if (!inherits(res, "error") && httr::status_code(res) == 200) {
      parsed <- httr::content(res, "parsed", encoding = "UTF-8")
      mat <- do.call(rbind, lapply(parsed$data, function(d) unlist(d$embedding)))
      return(mat)
    }
    code <- if (inherits(res, "error")) NA_integer_ else httr::status_code(res)
    if (!is.na(code) && code %in% c(400, 401, 403)) {
      stop("OpenAI embeddings error ", code, ": ", httr::content(res, "text", encoding = "UTF-8"))
    }
    Sys.sleep(2 ^ attempt)
  }
  stop("OpenAI embeddings failed after ", max_retries, " attempts.")
}
