"""Scores a TREC run file: score.py <qrels.tsv> <run.txt>"""
import sys

import pytrec_eval

qrels_path, run_path = sys.argv[1:]

qrels = {}
with open(qrels_path) as f:
    next(f)  # header
    for line in f:
        query, doc, relevance = line.split()
        qrels.setdefault(query, {})[doc] = int(relevance)

run = {}
with open(run_path) as f:
    for line in f:
        query, _, doc, _, score, _ = line.split()
        run.setdefault(query, {})[doc] = float(score)

per_query = pytrec_eval.RelevanceEvaluator(qrels, {"ndcg_cut.10", "recall.100"}).evaluate(run)

# average over every judged query, so a query with no results counts as zero
for metric, label in [("ndcg_cut_10", "nDCG@10"), ("recall_100", "recall@100")]:
    total = sum(scores[metric] for scores in per_query.values())
    print(f"{label}: {total / len(qrels):.4f}  ({len(qrels)} queries)")
