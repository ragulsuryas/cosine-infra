"""Picks the papers to search from the arXiv snapshot: make_subset.py <archive.zip> <out.jsonl> <how many>"""
import hashlib
import heapq
import json
import sys
import zipfile
from email.utils import parsedate_to_datetime

CATEGORIES = {"cs.CL", "cs.LG", "cs.IR", "cs.AI"}
FROM_YEAR = 2016


def first_version_year(paper):
    return parsedate_to_datetime(paper["versions"][0]["created"]).year


def wanted(paper):
    """Any of our categories, and first submitted in FROM_YEAR or later."""
    return (not CATEGORIES.isdisjoint(paper["categories"].split())
            and first_version_year(paper) >= FROM_YEAR)


def sample(papers, limit):
    """A repeatable random sample: keep the papers whose hashed ids are smallest."""
    heap = []  # (-hash, id, paper), so the largest hash is on top and dropped first
    matched = 0
    for paper in papers:
        matched += 1
        key = -int(hashlib.sha256(paper["id"].encode()).hexdigest(), 16)
        entry = (key, paper["id"], paper)
        if len(heap) < limit:
            heapq.heappush(heap, entry)
        else:
            heapq.heappushpop(heap, entry)
    return sorted((entry[2] for entry in heap), key=lambda p: p["id"]), matched


def clean(text):
    return " ".join(text.split())  # the snapshot wraps lines inside titles and abstracts


def metadata(paper):
    return {
        "id": paper["id"],
        "title": clean(paper["title"]),
        "abstract": clean(paper["abstract"]),
        "authors": clean(paper["authors"]),
        "categories": paper["categories"].split(),
        "created": parsedate_to_datetime(paper["versions"][0]["created"]).date().isoformat(),
    }


def read_snapshot(path):
    with zipfile.ZipFile(path) as archive, archive.open("arxiv-metadata-oai-snapshot.json") as lines:
        for line in lines:
            paper = json.loads(line)
            if wanted(paper):
                yield metadata(paper)


if __name__ == "__main__":
    source, target, limit = sys.argv[1:]
    papers, matched = sample(read_snapshot(source), int(limit))
    with open(target, "w") as out:
        for paper in papers:
            out.write(json.dumps(paper) + "\n")
    print(f"{matched} papers matched, wrote {len(papers)} to {target}")
