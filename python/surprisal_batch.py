#!/usr/bin/env python
"""surprisal_batch.py — GPT-2 surprisal for a whole CSV, model loaded ONCE.

Usage: python surprisal_batch.py <in_csv> <out_csv>
  in_csv : columns id, text
  out_csv: id, n_tokens, mean_surprisal_nats, perplexity
Resumable: skips ids already present in out_csv (appends).
"""
import sys, csv, math, os
import torch
from transformers import GPT2LMHeadModel, GPT2TokenizerFast

MODEL = "gpt2"
csv.field_size_limit(10_000_000)


def doc_surprisal(text, tok, model, stride=512, max_len=1024):
    ids = tok(text, return_tensors="pt", truncation=False).input_ids
    n = ids.size(1)
    if n < 2:
        return 0, float("nan"), float("nan")
    total, cnt, prev = 0.0, 0, 0
    for begin in range(0, n, stride):
        end = min(begin + max_len, n)
        trg = end - prev
        chunk = ids[:, begin:end]
        tgt = chunk.clone(); tgt[:, :-trg] = -100
        with torch.no_grad():
            loss = model(chunk, labels=tgt).loss
        c = int((tgt != -100).sum().item())
        total += loss.item() * c; cnt += c; prev = end
        if end == n:
            break
    nll = total / max(cnt, 1)
    return cnt, nll, math.exp(nll)


def main():
    if len(sys.argv) < 3:
        sys.exit("Usage: python surprisal_batch.py <in_csv> <out_csv>")
    inp, outp = sys.argv[1], sys.argv[2]

    done = set()
    if os.path.exists(outp):
        with open(outp, newline="", encoding="utf-8") as f:
            for row in csv.DictReader(f):
                done.add(row["id"])

    print("Loading GPT-2 ...")
    tok = GPT2TokenizerFast.from_pretrained(MODEL)
    model = GPT2LMHeadModel.from_pretrained(MODEL); model.eval()

    with open(inp, newline="", encoding="utf-8-sig") as f:
        rows = list(csv.DictReader(f))

    new = not os.path.exists(outp)
    with open(outp, "a", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        if new:
            w.writerow(["id", "n_tokens", "mean_surprisal_nats", "perplexity"])
        for i, r in enumerate(rows):
            if r["id"] in done:
                continue
            cnt, nll, ppl = doc_surprisal(r["text"], tok, model)
            w.writerow([r["id"], cnt, nll, ppl]); f.flush()
            print(f"[{i + 1}/{len(rows)}] {r['id']} ppl={ppl:.1f}")
    print("Done ->", outp)


if __name__ == "__main__":
    main()
