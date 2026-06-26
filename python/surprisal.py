#!/usr/bin/env python
"""surprisal.py - GPT-2 token surprisal / perplexity for ONE text file.

This is the ONLY Python in the project (decision locked): Python is used for
surprisal ONLY. Embeddings/summarization/SPI all go through the OpenAI API in R.

Usage:
    python surprisal.py <input_txt> <output_csv> [doc_id]

Writes a one-row CSV:
    doc_id, n_tokens, mean_surprisal_nats, mean_surprisal_bits, perplexity

mean_surprisal = mean per-token negative log-likelihood under GPT-2 (in-context
predictability = RI information-density anchor). Long docs use a sliding window
(GPT-2 context = 1024 tokens).
"""
import sys
import csv
import math
import torch
from transformers import GPT2LMHeadModel, GPT2TokenizerFast

MODEL_NAME = "gpt2"   # base GPT-2; held constant


def doc_surprisal(text, stride=512, max_len=1024):
    tok = GPT2TokenizerFast.from_pretrained(MODEL_NAME)
    model = GPT2LMHeadModel.from_pretrained(MODEL_NAME)
    model.eval()

    input_ids = tok(text, return_tensors="pt").input_ids
    n = input_ids.size(1)
    if n < 2:
        return 0, float("nan"), float("nan"), float("nan")

    total_nll, n_counted = 0.0, 0
    prev_end = 0
    for begin in range(0, n, stride):
        end = min(begin + max_len, n)
        trg_len = end - prev_end           # tokens scored in this window
        ids = input_ids[:, begin:end]
        target = ids.clone()
        target[:, :-trg_len] = -100        # only score the new tokens
        with torch.no_grad():
            loss = model(ids, labels=target).loss   # mean NLL over scored tokens
        counted = int((target != -100).sum().item())
        total_nll += loss.item() * counted
        n_counted += counted
        prev_end = end
        if end == n:
            break

    mean_nll = total_nll / max(n_counted, 1)         # nats / token
    return n_counted, mean_nll, mean_nll / math.log(2), math.exp(mean_nll)


def main():
    if len(sys.argv) < 3:
        sys.exit("Usage: python surprisal.py <input_txt> <output_csv> [doc_id]")
    inp, outp = sys.argv[1], sys.argv[2]
    doc_id = sys.argv[3] if len(sys.argv) > 3 else inp

    with open(inp, "r", encoding="utf-8") as f:
        text = f.read()

    ntok, nats, bits, ppl = doc_surprisal(text)
    with open(outp, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["doc_id", "n_tokens", "mean_surprisal_nats",
                    "mean_surprisal_bits", "perplexity"])
        w.writerow([doc_id, ntok, nats, bits, ppl])

    print(f"doc_id={doc_id} n_tokens={ntok} "
          f"mean_surprisal_nats={nats:.4f} perplexity={ppl:.2f}")


if __name__ == "__main__":
    main()
