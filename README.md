# search-engine

Hybrid search (own BM25 + embeddings in Qdrant, merged with reciprocal rank
fusion) over arXiv paper abstracts.

**Status: phase 1. BM25 works in code and is measured; there is no search API yet.**

## Layout

Three git repos, cloned side by side:

| Repo | What it is |
|---|---|
| `search-api/` | Spring Boot: public API (later BM25, fusion, explanations, rate limiting) |
| `embedding-service/` | FastAPI: embeddings, later RAG |
| `infra/` (this one) | local Qdrant, Makefile, `DECISIONS.md`, `RESULTS.md` |

## Run

Needs JDK 21, Python 3.12 and Docker. Run these from `infra/`.

    make setup         # create the Python virtualenv
    make test          # Java and Python tests (Qdrant not needed)
    make up            # start Qdrant (Docker must be running)
    make qdrant-check  # confirm Qdrant answers
    make eval-bm25     # download SciFact and score BM25 on it
    make eval-lucene   # the same test with Lucene, for comparison
    make subset        # pick arXiv papers; ARXIV_ZIP=/path/to/archive.zip
    make run-api       # http://localhost:8080/actuator/health
    make run-embed     # http://localhost:8000/health
