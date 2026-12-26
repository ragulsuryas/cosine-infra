# Decisions

## Phase 0

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Three repos: `search-api`, `embedding-service`, `infra` | One repo with service folders | Each service is built, tested and versioned on its own | Three clones; an API change between services needs two commits that must stay compatible |
| Spring Boot 3.5.16 | Spring Boot 4.x | The project spec says Spring Boot 3 | 3.5 left open-source support on 2026-06-30 (endoflife.date), so no further free security fixes. Moving to 4.x is the thing to do before any long-lived public deployment |
| Java 21, enforced by `java.version` and `JAVA_HOME` in the Makefile | Maven's default JDK (25 on the dev machine) | Matches the spec; LTS | Running `./mvnw` directly uses whatever `JAVA_HOME` says |
| Maven wrapper | System Maven | Same Maven version on every machine | Extra files in the repo |
| Python 3.12 virtualenv + pinned requirements | System Python 3.14; uv; Poetry | 3.14 is too new for the last Intel-Mac PyTorch (see below); uv is not installed | Only direct dependencies are pinned, not transitive ones |
| Qdrant image pinned to v1.21.0 | `latest` | Benchmarks must be repeatable | Manual upgrades; the cloud tier may run a different version |
| Qdrant bound to 127.0.0.1 without an API key | Exposed port with a key | Local only, nothing to leak | Cloud demo needs `QDRANT_URL` and `QDRANT_API_KEY` |

## Open for phase 2: where embeddings run

The dev machine is an Intel Mac. The last PyTorch release with Intel macOS
wheels is 2.2.2 (checked on PyPI, 2026-12-25). Options: run the embedding
service in a Linux container (current PyTorch), pin torch 2.2.2 natively
(old, and constrains sentence-transformers and numpy), or use an ONNX runtime.
Not decided, not tested.

## Phase 1: tokenizer

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Own tokenizer: lowercase, split on non-letter/non-digit | A library analyzer | The keyword core is written from scratch | Splits `bert-based` and `C++`; accented and plain spellings don't match |
| Lucene's default English stopword list | No stopword removal; a longer list | Small, known, and matches the planned baseline | Queries made of stopwords return nothing |
| No stemming yet | Porter or Snowball now | Measure without it first, so its effect is known | `model` and `models` don't match |

## Phase 1: inverted index

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| `HashMap<String, List<Posting>>` in memory | Parallel `int` arrays | Easiest to read; correct first | An object per posting uses more memory (not measured yet). Revisit in phase 5 |
| Internal document numbers in insertion order | String ids in postings | Small, and keeps posting lists sorted | Needs an id lookup; no update or delete |

## Phase 1: BM25 and top-K

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| `k1=1.2`, `b=0.75`, IDF `ln(1 + (N-df+0.5)/(df+0.5))` | `k1=0.9`, `b=0.4`; tuning on the test queries | Common defaults; IDF never negative; no tuning on test data | May not be the best values for this data |
| Score one query word at a time into a `HashMap` | Score array; WAND | Short and easy to check | Scores every matching document. Revisit in phase 5 |
| Min-heap of size k | Sort all matches | O(n log k) instead of O(n log n) | A little more code |
| Repeated query words count once | Weight by query frequency | Simple | Differs from Lucene, which adds a repeated term twice |

## Phase 1: baseline and subset

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Lucene as a test-scoped dependency | A main dependency; a separate project | Never ships with the application | The baseline runner lives under `src/test` |
| Any of the four categories | Primary category only | Includes cross-listed work | Some papers are mainly about other fields |
| Year of the first version | `update_date` | An old paper revised recently is still old | None known |
| 200,000 by smallest hash of the id | Newest 200,000; random without a seed | Repeatable, and covers every year | Drops more than half of the matching papers, including recent ones |

## Phase 2: embedding service

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| `bge-small-en-v1.5` (MIT), revision pinned | Larger bge models | Project spec; small and CPU friendly | Possibly lower quality than larger models |
| Linux container with CPU-only PyTorch 2.16.0 | Native PyTorch 2.2.2 on the Intel Mac | Current versions, close to deployment | 2.36 GB image |
| Separate, older pins for native Intel Mac use | No local install | The editor and local runs work | Two version sets; their vectors have not been compared |
| Query instruction added to queries only | None; on both | The model authors' recommendation for retrieval | Callers must say which kind of text they send |
| Unit-length vectors | Raw vectors | Dot product and cosine rank the same | None known |

## Phase 2: indexing and semantic search

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Indexer asks Qdrant which papers it already has | Saving vectors to files first | Much simpler code | Deleting Qdrant's data means embedding again; changed text is not noticed |
| `VectorStore` interface covering search only | Also covering writes | Only the Python indexer writes | Swapping the store also means changing the indexer |
| Plain REST calls to Qdrant | Qdrant's Java client | No extra dependency | Request and response shapes are maintained by hand |
| HTTP/1.1 client with timeouts, 503 on failure | Java's default HTTP client; failing over to keyword search | Predictable, and the caller knows which search ran | Semantic search stops if either service is down |

## Phase 6: answers with citations (built before hybrid search)

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Gemini Flash-Lite, free tier | Claude API (paid); local model | No fee, light, nothing to run | Google may use free-tier data; limits can change |
| Keyword search picks 5 abstracts | Semantic; hybrid | Covers all 200,000 papers. Revisit with hybrid | Misses papers that use other words |
| Numbered sources; unknown numbers rejected | Trusting the model's citations | Cheap check against made-up citations | Cannot check that a paper supports the claim |
| Limits: 300-character question, 5 sources, 50 a day | No caps | Protects the free quota | The daily count resets on restart and is shared by all users |

Follow-up questions:

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Follow-ups reuse the papers of the first question | A new search per follow-up (tried: found unrelated papers) | Keeps the context; no extra quota | A new topic needs a new search |
| The browser keeps the chat and sends the last 3 turns | Sessions stored on the server | Nothing to store | Lost on reload |

## Phase 3: hybrid search

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Reciprocal rank fusion, K = 60 | Weighted sum of scores | BM25 and similarity scores are on different scales; nothing to tune | Ignores how far apart two scores are |
| Top 100 from each search | Only the top 10 | A paper ranked low in one list can still rise | More work per query |
| Error (503) when semantic search is down | Silently showing keyword results | The user should know what they are looking at | Hybrid is unavailable then |

Rate limiting:

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Token bucket, written here | Bucket4j; fixed window | Small, allows bursts, easy to explain | Ours to maintain |
| Per IP address: 60 searches and 5 questions a minute | API keys; accounts | No logins exist | People behind one address share a limit |
| Buckets in memory | Redis | One server | Reset on restart; not shared between servers |
| Use the connection address only | Trusting X-Forwarded-For | The header can be faked | Behind a proxy all users look like one; revisit at deployment |

## Phase 5: index on disk

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| JSON files: postings as lines, word positions and lengths loaded | Binary format; database | Readable and short to write | Larger and slower to parse than binary |
| Positional file reads | Memory mapping | Less code; the OS still caches the file | A copy and a parse per query word |
| Built at startup when missing or out of date | A separate indexing job | One command to run | First start is slower |
| Paper details stay in memory | Reading them from disk | Small at 10,000 papers | Grows with the data |
| 10,000 papers from 2016; at most 100,000 vectors | 200,000 from 2018 | Quick to index; Qdrant stays under 1 GB | Less to find |

## Phase 7: Cloud Run

| Chosen | Rejected | Why | Cost |
|---|---|---|---|
| Java serves the built UI | Separate static hosting | One public address, no CORS | A UI change redeploys Java |
| Python service private, called with an identity token | Public with a shared password | Nobody else can use the Gemini key | A little Google-specific code |
| Sleep when idle, at most one instance each | An instance always on | Low cost; in-memory limits stay meaningful | Slow first request; little capacity |
| Images built on the laptop | Cloud Build | Nothing extra to set up | Uploading images takes a while |

To deploy: add LLM_API_KEY, QDRANT_CLOUD_URL and QDRANT_CLOUD_API_KEY to infra/.env, upload the
vectors, then `PROJECT=<id> infra/deploy/deploy.sh`.
