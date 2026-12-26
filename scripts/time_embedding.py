"""Times the embedding service on real papers: time_embedding.py <papers.jsonl> [service url]"""
import json
import sys
import time
import urllib.request

SAMPLE = 512
BATCH = 64


def embed(url, texts):
    body = json.dumps({"texts": texts, "type": "passage"}).encode()
    request = urllib.request.Request(url + "/embed", body, {"Content-Type": "application/json"})
    with urllib.request.urlopen(request) as response:
        return json.load(response)["vectors"]


path = sys.argv[1]
url = sys.argv[2] if len(sys.argv) > 2 else "http://localhost:8000"

with open(path) as f:
    lines = f.readlines()
# evenly spaced through the file, so the sample covers all years
papers = [json.loads(line) for line in lines[:: len(lines) // SAMPLE][:SAMPLE]]
texts = [paper["title"] + " " + paper["abstract"] for paper in papers]

embed(url, texts[:BATCH])  # warm-up, not timed
start = time.perf_counter()
for i in range(0, len(texts), BATCH):
    embed(url, texts[i : i + BATCH])
seconds = time.perf_counter() - start

rate = len(texts) / seconds
print(f"{len(texts)} papers in {seconds:.1f} s = {rate:.1f} papers/s (batch {BATCH})")
print(f"estimate for {len(lines):,} papers: {len(lines) / rate / 3600:.1f} hours")
