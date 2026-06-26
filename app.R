# app.R — document browser for the RI summarization study.
# Run from project ROOT:  shiny::runApp("app.R")   (RStudio: "Run App").
# Pick any document and see its text, word/char counts, type/date, and summary.
# Auto-loads the best available source:
#   data/processed/measures.csv  (full measures, after the pipeline)  ->
#   data/processed/corpus.csv    (merged corpus, after 05_ingest)     ->
#   data/raw/*/*.csv             (scraped, not yet measured)
# Optional: a live 150-word summary for the selected doc if OPENAI_API_KEY is set.

library(shiny)
library(DT)

# ---- optional live-summary support (safe if key/functions unavailable) ----
LIVE_OK <- tryCatch({
  source("scripts/00_config.R")          # key + MODEL + libs (stops if no key)
  source("functions/openai_client.R")
  source("functions/prompt_engine.R")
  TRUE
}, error = function(e) FALSE)

wc <- function(x) lengths(gregexpr("\\S+", x))     # word count, no extra deps

box <- function(label, value, sub = "") {
  div(style = "flex:1; min-width:130px; background:#f4f6f8; border:1px solid #e1e5ea;
               border-radius:10px; padding:12px 14px; margin:6px;",
      div(style = "font-size:11px; color:#5b6770; text-transform:uppercase; letter-spacing:.04em;", label),
      div(style = "font-size:22px; font-weight:700; color:#1a2b3c; word-break:break-word;", value),
      div(style = "font-size:11px; color:#8a949e;", sub))
}

# ---- load the best available document source ----
read1 <- function(f) {
  df <- tryCatch(read.csv(f, stringsAsFactors = FALSE, fileEncoding = "UTF-8-BOM"),
                 error = function(e) read.csv(f, stringsAsFactors = FALSE))
  names(df) <- tolower(names(df)); df
}

proto_row <- function() {
  pf <- "data/raw/sample_fomc.txt"
  if (!file.exists(pf)) return(NULL)
  txt  <- paste(readLines(pf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  summ <- if (file.exists("cache/prototype_openai.rds")) readRDS("cache/prototype_openai.rds")$summary else NA_character_
  data.frame(doc_id = "sample_fomc (prototype)", type = "central_bank (proto)",
             date = NA_character_, text = txt, summary = summ, stringsAsFactors = FALSE)
}

std <- function(d, f = NULL) {
  data.frame(
    doc_id  = if ("doc_id" %in% names(d)) as.character(d$doc_id) else paste0(basename(f), "_", seq_len(nrow(d))),
    type    = if ("type"   %in% names(d)) as.character(d$type)   else basename(dirname(f)),
    date    = if ("date"   %in% names(d)) as.character(d$date)   else NA_character_,
    text    = if ("text"   %in% names(d)) as.character(d$text)   else NA_character_,
    summary = NA_character_, stringsAsFactors = FALSE)
}

load_corpus <- function() {
  if (file.exists("data/processed/measures.csv")) {
    df <- read1("data/processed/measures.csv")
    if (!"summary" %in% names(df)) df$summary <- NA_character_
    src <- "measures.csv (full measures)"
  } else {
    if (file.exists("data/processed/corpus.csv")) {
      df <- std(read1("data/processed/corpus.csv"), "corpus.csv")
      src <- "corpus.csv (merged corpus)"
    } else {
      files <- list.files("data/raw", pattern = "\\.csv$", recursive = TRUE, full.names = TRUE)
      if (length(files)) {
        df <- do.call(rbind, lapply(files, function(f) std(read1(f), f)))
        src <- "data/raw/*/*.csv (scraped, not yet measured)"
      } else {
        df <- NULL; src <- "none"
      }
    }
    p <- proto_row()
    if (!is.null(p)) df <- if (is.null(df)) p else rbind(df[, names(p)], p)
    if (!is.null(df) && src == "none") src <- "prototype only"
  }
  if (is.null(df)) return(list(df = NULL, src = src))
  if (!"date" %in% names(df)) df$date <- NA_character_
  if (!"type" %in% names(df)) df$type <- NA_character_
  df <- df[!is.na(df$text) & nzchar(df$text), , drop = FALSE]
  df$n_words <- wc(df$text); df$n_chars <- nchar(df$text)
  list(df = df, src = src)
}

ui <- fluidPage(
  tags$head(tags$style(HTML(
    "body{font-family:system-ui,'Segoe UI',Arial,sans-serif;}
     .txtbox{white-space:pre-wrap; background:#fff; border:1px solid #e1e5ea; border-radius:8px;
             padding:12px; height:460px; overflow:auto; font-size:13px; line-height:1.55;}"))),
  titlePanel("AI Summarization & Information Cost — document browser"),
  div(style = "color:#8a949e; margin-top:-8px;", textOutput("srcline")),
  br(),
  fluidRow(
    column(3, selectInput("type", "Type", choices = NULL)),
    column(7, selectInput("doc", "Document", choices = NULL, width = "100%")),
    column(2, actionButton("reload", "Reload", class = "btn-sm"), style = "margin-top:25px;")
  ),
  uiOutput("boxes"),
  br(),
  tabsetPanel(
    tabPanel("Document text", br(), div(class = "txtbox", textOutput("doctext"))),
    tabPanel("Summary (150w)", br(), uiOutput("summary_ui")),
    tabPanel("Measures", br(), DTOutput("measures")),
    tabPanel("Groups overview", br(),
      p("Mean of every measure by document group (populated after 20_measure_corpus.R)."),
      DTOutput("groups"))
  )
)

server <- function(input, output, session) {
  store <- reactiveVal(load_corpus())
  gen   <- reactiveValues()                 # live-generated summaries, keyed by doc_id
  observeEvent(input$reload, store(load_corpus()))

  output$srcline <- renderText({
    s <- store()
    if (is.null(s$df)) "No documents found — scrape a corpus first."
    else sprintf("Source: %s  ·  %d documents", s$src, nrow(s$df))
  })

  observe({
    df <- store()$df; req(df)
    updateSelectInput(session, "type", choices = c("All", sort(unique(df$type))), selected = "All")
  })

  filtered <- reactive({
    df <- store()$df; req(df)
    if (!is.null(input$type) && input$type != "All") df <- df[df$type == input$type, , drop = FALSE]
    df
  })

  observeEvent(filtered(), {
    df <- filtered(); req(nrow(df) > 0)
    labels  <- sprintf("%s | %s | %s", ifelse(is.na(df$date), "—", df$date),
                       df$type, substr(df$doc_id, 1, 70))
    updateSelectInput(session, "doc", choices = setNames(df$doc_id, labels))
  })

  cur <- reactive({
    df <- filtered(); req(input$doc)
    row <- df[df$doc_id == input$doc, , drop = FALSE]
    req(nrow(row) == 1); row
  })

  output$boxes <- renderUI({
    r <- cur()
    div(style = "display:flex; flex-wrap:wrap;",
        box("Words", format(r$n_words, big.mark = ","), "original document"),
        box("Characters", format(r$n_chars, big.mark = ","), ""),
        box("Type", r$type, ""),
        box("Date", ifelse(is.na(r$date), "—", r$date), ""))
  })

  output$doctext <- renderText(cur()$text)

  output$summary_ui <- renderUI({
    r <- cur()
    has_cached <- "summary" %in% names(r) && !is.na(r$summary) && nzchar(r$summary)
    if (has_cached) {
      tagList(p(strong(sprintf("Cached summary (%d words):", wc(r$summary)))),
              div(class = "txtbox", style = "height:300px;", r$summary))
    } else if (!is.null(gen[[input$doc]])) {
      s <- gen[[input$doc]]
      tagList(p(strong(sprintf("Live summary (%d words; %.0f%% of original):",
                               wc(s), 100 * wc(s) / r$n_words))),
              div(class = "txtbox", style = "height:300px;", s))
    } else if (LIVE_OK) {
      tagList(p("No summary cached for this document."),
              actionButton("gen", "Generate 150-word summary (live)", class = "btn-primary"),
              br(), br(), textOutput("gen_status"))
    } else {
      p("No summary available. Run the measurement pipeline, or set OPENAI_API_KEY to enable live summaries.")
    }
  })

  observeEvent(input$gen, {
    r <- cur(); req(LIVE_OK)
    output$gen_status <- renderText("Generating ... (a few seconds)")
    s <- tryCatch(call_openai(build_prompt(r$text, frame = "neutral", max_words = 150)),
                  error = function(e) paste("Error:", conditionMessage(e)))
    gen[[input$doc]] <- s
    output$gen_status <- renderText("")
  })

  output$measures <- renderDT({
    r <- cur()
    num <- r[, vapply(r, is.numeric, logical(1)), drop = FALSE]
    if (!ncol(num))
      return(datatable(data.frame(Note = "No measures yet — run the measurement pipeline."),
                       rownames = FALSE, options = list(dom = "t")))
    tab <- data.frame(Measure = names(num), Value = as.numeric(num[1, ]), check.names = FALSE)
    datatable(tab, rownames = FALSE, options = list(dom = "t", pageLength = 40))
  })

  output$groups <- renderDT({
    df <- store()$df; req(df)
    keep <- names(df)[vapply(df, is.numeric, logical(1))]
    if (!length(keep))
      return(datatable(data.frame(Note = "No measures yet — run scripts/20_measure_corpus.R."),
                       rownames = FALSE, options = list(dom = "t")))
    agg <- aggregate(df[keep], by = list(type = df$type),
                     FUN = function(x) round(mean(x, na.rm = TRUE), 3))
    n_by <- as.data.frame(table(type = df$type), stringsAsFactors = FALSE)
    names(n_by) <- c("type", "n")
    out <- merge(n_by, agg, by = "type")
    datatable(out, rownames = FALSE, options = list(dom = "t", scrollX = TRUE, pageLength = 20))
  })
}

shinyApp(ui, server)
