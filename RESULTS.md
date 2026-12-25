# Results

Every figure here must come from a script in this repo, with the command and the
machine it ran on. Anything not listed has not been measured.

## SciFact (BEIR), keyword search

Measured 2026-12-25 on the development machine below. Command, from `infra/`:

    make eval-bm25

5,183 documents, 300 test queries, scored with `pytrec_eval`.

| System | nDCG@10 | recall@100 |
|---|---|---|
| Own BM25 (k1=1.2, b=0.75, stopwords removed, no stemming) | 0.6645 | 0.8859 |

Two runs produced identical run files. No parameters were tuned. Latency has not
been measured.

## SciFact, Lucene 10.6.1 baseline

Same date, machine, data and scorer. `make eval-lucene`, same k1 and b.

| System | nDCG@10 | recall@100 |
|---|---|---|
| Own BM25 | 0.6645 | 0.8859 |
| Lucene, our tokens | 0.6639 | 0.8826 |
| Lucene, StandardAnalyzer, same stopwords | 0.6657 | 0.8826 |
| Lucene, EnglishAnalyzer (stemming) | 0.6865 | 0.9282 |

The first two rows share tokens, so their closeness is evidence that the scoring
is right. The cause of the small gap has not been investigated. EnglishAnalyzer
differs from our tokenizer in more than stemming (possessives, word splitting),
so its gain is not purely the effect of stemming.

## arXiv subset

`make subset`, from the Kaggle archive whose snapshot file is dated 2026-12-21.
478,768 papers matched (cs.CL, cs.LG, cs.IR or cs.AI; first version 2018 or
later); 200,000 kept by hashed id. The output file is 296 MB.

## Development machine

Intel Core i9-9880H @ 2.30 GHz, 32 GB RAM, macOS
(`sysctl -n machdep.cpu.brand_string hw.memsize`).
