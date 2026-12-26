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

## Embedding speed

Measured 2026-12-25. `bge-small-en-v1.5` in the `embedding-service` Docker image
(16 CPUs and about 12 GB given to Docker), on the machine below. Start the
service, then from `infra/`: `make time-embedding`.

512 papers evenly spaced through the subset, batches of 64.

| Run | Papers per second | Estimate for 200,000 |
|---|---|---|
| 1 | 8.5 | 6.6 hours |
| 2 | 5.7 | 9.7 hours |

The runs differ widely and the cause was not investigated; other load on the
machine was not controlled. Treat the estimate as rough.

## Development machine

Intel Core i9-9880H @ 2.30 GHz, 32 GB RAM, macOS
(`sysctl -n machdep.cpu.brand_string hw.memsize`).

## Index in memory vs on disk (10,000 papers, 2016 onwards)

Command: `make subset` then `make bench-index`. Measured on Intel(R) Core(TM) i9-9880H CPU @ 2.30GHz, 32 GB, macOS, on 2026-12-26, one run.
The subset: 494,394 papers matched, 10,000 kept (15.4 MB).

| | In memory | On disk |
|---|---|---|
| Ready to search | 1.21 s to read and build | 0.14 s to open (0.28 s once, to save) |
| Heap used by the index | 35 MB | 5 MB |
| Query, median / 95th percentile | 0.88 / 1.73 ms | 1.18 / 2.50 ms |
| Files | none | postings 7.3 MB, terms 0.9 MB, docs 0.2 MB |

200 queries (paper titles), top 10, results identical. Times exclude reading the paper details, which both versions do.
Heap figures are approximate (taken after System.gc).

## Keyword vs semantic vs hybrid

Measured on Intel(R) Core(TM) i9-9880H CPU @ 2.30GHz, 32 GB, macOS, on 2026-12-26, one run.

### Quality on BEIR SciFact (5,183 documents, 300 test queries)

Command: `make eval-hybrid` (embedding service running).

| Mode | nDCG@10 | recall@100 |
|---|---|---|
| Keyword (own BM25) | 0.6645 | 0.8859 |
| Semantic (bge-small-en-v1.5) | 0.7127 | 0.9417 |
| Hybrid (RRF, K=60, top 100 of each) | 0.7102 | 0.9650 |

Hybrid found the most relevant documents in the top 100. Its top 10 ranking was about level with semantic
(0.0025 lower; no significance test was run). Semantic vectors are compared one by one in the evaluation, not through Qdrant.

### Speed through the running service (10,000 papers)

Command: `make time-search` (whole app running).

| Mode | Median | 95th percentile |
|---|---|---|
| Keyword | 27.2 ms | 132.1 ms |
| Semantic | 95.5 ms | 245.7 ms |
| Hybrid | 107.6 ms | 296.1 ms |

50 queries (paper titles), one at a time, after a warm-up, including HTTP. A laptop with other programs running.
