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
	cd ../embedding-service && .venv/bin/python -m uvicorn app.main:app --port 8000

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

subset:
	python3.12 scripts/make_subset.py "$(ARXIV_ZIP)" data/arxiv-subset.jsonl

test-scripts:
	python3.12 -m unittest discover -s scripts
