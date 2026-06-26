# AI Summarization & Information Cost (Rational Inattention)

Measurement study. See **CLAUDE.md** for the full brief and locked decisions.

## Setup
- R 4.6. Put your key in `.Renviron` (project root) as `OPENAI_API_KEY=...` (gitignored).
- One-time Python env (used for **surprisal only**):
  `Rscript scripts/01_setup_python.R`  (miniconda + torch + transformers via reticulate).

## Corpus — 100 documents per type
Scrapers (in `python/`) write one CSV per source into the matching **type folder**
(the folder name becomes the study `type`). Each CSV needs at least a `text` column;
`doc_id`/`date` are used if present. Loose `.txt`/`.pdf` files in these folders are also
picked up.

| Folder | Type | Character | Scraper |
|---|---|---|---|
| `data/raw/legal/`        | legal / terms-and-conditions | noise-heavy  | `python/legal_scraper.ipynb` |
| `data/raw/central_bank/` | ECB / Fed statements         | signal-dense | `python/fomc_scraper.ipynb`  |

Then merge everything into one tidy table:
`Rscript scripts/05_ingest_corpus.R`  →  `data/processed/corpus.csv`
(columns: `doc_id, type, source, date, source_file, n_words, text`).

## Prototype (1 document — Build step 1)
`Rscript scripts/10_prototype.R`  →  `data/processed/prototype_measures.csv`
(summary + concentration + ILI + SPI via OpenAI; surprisal via local GPT-2).

## View results
`shiny::runApp("app.R")`  (or open `app.R` in RStudio → **Run App**).
Concise dashboard: key measures, original vs summary side-by-side, SPI fact table.

## Scripts
`00_config.R` · `01_setup_python.R` · `05_ingest_corpus.R` · `10_prototype.R`
(`02/03/04_*.R` = earlier starters, kept for reference.)
