# Project: AI Summarization & Information Cost (Rational Inattention)

## What this project is
A **measurement study** (target: working paper / article). We measure how AI-generated
summaries transform the information-processing cost of decision-relevant texts, using
**Rational Inattention (RI) as the motivating lens** — NOT a test of RI. No agent/choice
modeling in this paper; that is explicit future work.

**One-line contribution:** AI summaries are information-cost *transformations* (not mere
length reductions); we measure how the information-cost profile changes and how that change
depends on a document's signal-to-noise structure.

## Design (locked)
- **Corpus — 2 core types:** (1) legal / terms-and-conditions = *noise-heavy*; (2) central-bank
  **minutes — Fed FOMC** = *signal-dense* (the full multi-section document, NOT the short statement;
  chosen so 150w summarization is a real compression and length is comparable to the legal pole).
  **Corpus size rule:** central-bank = ALL FOMC minutes **2007–present** (~150); legal = OPP-115 (~100–115).
  Target ~100+ per type; **unbalanced n across types is fine** (doc FE + clustered SEs). Optional expansion if ahead:
  **SEC 10-K/10-Q MD&A** (mixed middle; via EDGAR API, ~100 recent post-2020: 60×10-K Item 7 +
  40×10-Q Item 2, large-cap S&P 500 subset; clean-boundary extraction skips banks/by-reference
  filers, so the sample skews to standard filers), then crypto whitepapers.
- **Summarizer (the "treatment"):** ONE fixed general-purpose LLM, held constant.
  Core = **neutral vs. investor-focused prompt** (2 cells). Length: **150 words core**, 80 words
  as robustness. Each document → original + summaries.
- **Retrieval:** R only — `rvest`, `pdftools`, `readr`; sources = Kaggle, ECB/Fed sites, GitHub,
  PDFs. No complex scraping/APIs.

## Measurement stack (locked shortlist)
**Controls (not findings):** token count (+ sentence count).
**Cost dimensions (→ ICI):**
1. Readability: **Flesch–Kincaid Grade Level** (one only; report finance caveat)
2. Information density (RI anchor): **LM surprisal / perplexity**
3. Redundancy: **gzip compression ratio** (also the SNR denominator)
4. Lexical diversity: **MTLD** (length-robust)
5. Semantic concentration: **mean pairwise sentence-embedding cosine similarity** (also SNR numerator)

**Change / signal:**
6. Semantic change → **ILI = 1 − (original vs. summary embedding similarity)**
7. Signal preservation → **SPI (AI-assisted):** LLM extracts K decision-relevant facts from the
   original → verify each is supported by the summary → SPI = supported / K.

**Skipped for v1:** syntactic complexity (future work); raw Shannon / n-gram entropy
(surprisal subsumes "predictability in context" more faithfully).

## Constructs & hypotheses
- **ICI** = first principal component of standardized {readability, surprisal, redundancy, MTLD,
  concentration}. ALSO report components separately (no black-box single number).
- **SNR** = z(concentration) / z(redundancy).
- **ILI** = semantic change. **SPI** = decision-relevant fact retention.

- **H1:** AI summaries reduce ICI (paired, original vs. summary). **CONTROL FOR LENGTH.**
- **H2:** ICI change differs across document **TYPES** (categorical dummies).
- **H3:** trade-off among compression, ILI, and SPI (efficiency vs. richness). Key contrast:
  high ILI + high SPI = efficient (cut noise, kept signal); high ILI + low SPI = destructive.
- **H4:** ICI change depends on the **CONTINUOUS SNR** (interaction).
  (H2 = categorical type; H4 = continuous SNR — keep these distinct.)
- PCA builds ICI + maps the space; clustering = exploratory document profiles. **Secondary/optional.**

## Tooling (locked)
- **R:** data collection, easy measures (token/sentence count; Flesch–Kincaid + MTLD via
  `quanteda`/`koRpus`; gzip ratio), ALL stats/regressions, figures.
- **Python** (env bootstrapped via `reticulate` + miniconda; standalone `python/surprisal.py` → CSV that R reads):
  - **Surprisal/perplexity ONLY** → **local GPT-2** (Hugging Face `transformers`). No logprob API needed.
    **Python is used for NOTHING else in this project** (decision locked).
  - Embeddings (concentration + original–summary similarity) → **OpenAI `text-embedding-3-small`** (same key).
- **One general LLM API (OpenAI, LOCKED):** treatment model = **`gpt-4o-mini-2024-07-18`** (pinned snapshot)
  for summarization + SPI fact extraction & verification; **`text-embedding-3-small`** for embeddings.
  Key read from `OPENAI_API_KEY` in `.Renviron` (gitignored; never hardcode). Held constant for the whole study.
- **DO NOT use FinBERT / FIN2SUM in the multi-domain version:** FinBERT is an encoder (no clean
  surprisal) and both are finance-tuned → breaks cross-domain comparability. Finance-only variant
  could use them only as a validation layer on the financial subset.
- Practical: don't force everything into R. R for data/easy-measures/stats; Python for surprisal + embeddings.

## Econometrics / guardrails (hold all week)
- **Paired design:** document fixed effects + clustered SEs (each doc = original + summary).
  Not a plain cross-sectional AI dummy.
- **Length-normalize every measure;** report a length-vs-density decomposition (separate
  "shorter" from "denser").
- Report cost dimensions separately, not only the composite ICI.
- Keep ILI/SPI claims modest (semantic change ≠ decision-relevant loss; SPI via fixed, validated prompts).
- **Validate AI-derived measures** (SPI, concentration) on a hand-checked sample; report agreement.

## Build order
1. **Setup:** R project + packages; Python env (`transformers` only, for surprisal) via reticulate+miniconda;
   confirm OpenAI API (chat + embeddings). Prototype surprisal (Python) + embeddings (OpenAI) on ONE document
   before scaling.
2. **Easy measures in R** (token count, Flesch–Kincaid, MTLD, gzip) → working pipeline skeleton.
3. **Collect 2 core corpora;** run summarizer.
   **SEQUENCING (locked):** build the ENTIRE analysis pipeline on ONE summary condition first
   (neutral, 150w); return to the full **2×2 (neutral/investor × 150w/80w)** only AFTER the whole
   analysis works. The 2×2 is already parameterized in `functions/prompt_engine.R` (`frame=`, `max_words=`)
   — do NOT wire it into the batch summarizer until then.
4. **Surprisal (Python GPT-2) + embeddings (OpenAI `text-embedding-3-small`)** (concentration,
   original–summary similarity) at scale.
5. **SPI** (AI-assisted: extract facts → verify retention → ratio).
6. **Assemble indices** (PCA→ICI, ratio→SNR, ILI, SPI); run regressions H1–H4; figures.
7. **Write-up;** limitations (single model; semantic change ≠ decision loss; SNR proxy) +
   future work (endogenous channel choice; link to choice behavior).

## Open decisions / TODO
- **DECIDE: finance-only vs. multi-domain framing** (sets corpus + whether FinBERT/FIN2SUM enter
  as validation). Intro currently uses the bridge framing: structure-general, finance as lead case.
- **Lock exact SNR / concentration / redundancy operationalizations** when coding (cite precedent).
- **VERIFY all intro citations before submission.** Flagged [verify]: Gilbert et al. 2023
  (semantic compression metrics), FIN2SUM / Wilson 2024, Pardo 2025, Alduais 2022, Boubaker 2019,
  Huang 2025, Lee 2024, Li 2023. RI review cite = **Maćkowiak, Matějka & Wiederholt 2023 (JEL)**.

## Reading (deep set)
RI foundation: Matějka & McKay (2015); Caplin & Dean (2015); Maćkowiak–Matějka–Wiederholt
(2023, JEL review); Gabaix (2019, *Behavioral Inattention*).
Measurement methods: Jurafsky & Martin (language-models/perplexity + vector-semantics chapters);
McCarthy & Jarvis (2010, MTLD); Loughran–McDonald (financial text complexity — optional/validation).
