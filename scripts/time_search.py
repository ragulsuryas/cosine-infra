"""Times keyword, semantic and hybrid search against the running service: time_search.py <papers.jsonl>"""
import json
import statistics
import sys
import time
import urllib.parse
import urllib.request

URL = "http://localhost:18080/search"
QUERIES = 50
PAUSE = 1.05  # stays under the service's limit of 60 searches a minute once the first burst is used
MODES = ["keyword", "semantic", "hybrid"]


def request(query, mode):
    address = URL + "?" + urllib.parse.urlencode({"q": query, "mode": mode})
    started = time.perf_counter()
    with urllib.request.urlopen(address) as response:
        response.read()
    elapsed = (time.perf_counter() - started) * 1000
    time.sleep(PAUSE)
    return elapsed


with open(sys.argv[1]) as papers:
    titles = [json.loads(line)["title"] for line in papers]
queries = titles[::len(titles) // QUERIES][:QUERIES]

for mode in MODES:  # warm-up, not counted
    request(queries[0], mode)

times = {mode: [] for mode in MODES}
for query in queries:  # modes are interleaved, so a busy moment affects all of them
    for mode in MODES:
        times[mode].append(request(query, mode))

print(f"{len(titles)} papers, {len(queries)} queries (paper titles), top 10, one at a time")
for mode in MODES:
    ordered = sorted(times[mode])
    print(f"{mode:9} median {statistics.median(ordered):6.1f} ms   95th percentile {ordered[int(len(ordered) * 0.95)]:6.1f} ms")
