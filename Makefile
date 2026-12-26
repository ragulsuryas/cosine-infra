export JAVA_HOME := $(shell /usr/libexec/java_home -v 21 2>/dev/null || echo $$JAVA_HOME)
PY := ../embedding-service/.venv/bin/python

.PHONY: up down qdrant-check setup test test-java test-python run-api run-embed

up:
	docker compose up -d

down:
	docker compose down

qdrant-check:
	curl -sf http://localhost:6333/readyz && echo
	curl -sf http://localhost:6333/ && echo

setup:
	python3.12 -m venv ../embedding-service/.venv
	$(PY) -m pip install -q -r ../embedding-service/requirements-dev.txt

test: test-java test-python test-scripts

test-java:
	cd ../search-api && ./mvnw -q test

test-python:
	cd ../embedding-service && .venv/bin/python -m pytest -q

run-api:
	cd ../search-api && ./mvnw spring-boot:run

run-embed:
	docker build -t embedding-service ../embedding-service
	docker run --rm -p 127.0.0.1:8000:8000 embedding-service

.PHONY: eval-bm25

.venv:
	python3.12 -m venv .venv
	.venv/bin/python -m pip install -q -r scripts/requirements.txt

data/scifact:
	python3.12 scripts/download_scifact.py

eval-bm25: .venv data/scifact
	cd ../search-api && ./mvnw -q compile exec:java -Dexec.mainClass=dev.arxivsearch.eval.Bm25Run -Dexec.args="../infra/data/scifact ../infra/data/bm25.run"
	.venv/bin/python scripts/score.py data/scifact/qrels/test.tsv data/bm25.run

.PHONY: eval-lucene subset test-scripts

eval-lucene: .venv data/scifact
	cd ../search-api && ./mvnw -q test-compile exec:java -Dexec.classpathScope=test -Dexec.mainClass=dev.arxivsearch.eval.LuceneRun -Dexec.args="../infra/data/scifact ../infra/data"
	for run in data/lucene-*.run; do echo "== $$run"; .venv/bin/python scripts/score.py data/scifact/qrels/test.tsv $$run; done

ARXIV_ZIP ?= $(HOME)/Downloads/archive.zip

PAPERS ?= 10000

subset:
	python3.12 scripts/make_subset.py "$(ARXIV_ZIP)" data/arxiv-subset.jsonl $(PAPERS)

.PHONY: bench-index qdrant-size

bench-index:
	cd ../search-api && ./mvnw -q compile exec:java -Dexec.mainClass=dev.arxivsearch.eval.IndexBenchmark -Dexec.args="../infra/data/arxiv-subset.jsonl ../infra/data/index-bench"

qdrant-size:
	docker compose exec qdrant du -sh /qdrant/storage

test-scripts:
	python3.12 -m unittest discover -s scripts

.PHONY: time-embedding

EMBED_URL ?= http://localhost:8000

time-embedding:
	python3.12 scripts/time_embedding.py data/arxiv-subset.jsonl $(EMBED_URL)

.PHONY: index try

LIMIT ?= $(PAPERS)
INDEXER = cd ../embedding-service && EMBED_URL=$(EMBED_URL) python3.12 -m

index:
	$(INDEXER) indexer.index_papers ../infra/data/arxiv-subset.jsonl --limit $(LIMIT)

try:
	@$(INDEXER) indexer.try_search "$(Q)"

.PHONY: eval-hybrid time-search

# quality of keyword, semantic and hybrid on SciFact; needs the embedding service
eval-hybrid: eval-bm25
	cd ../search-api && ./mvnw -q compile exec:java -Dexec.mainClass=dev.arxivsearch.eval.HybridRun -Dexec.args="../infra/data/scifact ../infra/data $(EMBED_URL)"
	for mode in semantic hybrid; do echo "== $$mode"; .venv/bin/python scripts/score.py data/scifact/qrels/test.tsv data/$$mode.run; done

# speed of the three modes; needs the whole app running
time-search:
	python3.12 scripts/time_search.py data/arxiv-subset.jsonl
