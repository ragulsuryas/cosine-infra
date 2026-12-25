"""Downloads BEIR SciFact into infra/data/scifact."""
import hashlib
import io
import pathlib
import subprocess
import zipfile

URL = "https://public.ukp.informatik.tu-darmstadt.de/thakur/BEIR/datasets/scifact.zip"
FILES = ["corpus.jsonl", "queries.jsonl", "qrels/test.tsv"]
TARGET = pathlib.Path(__file__).resolve().parent.parent / "data" / "scifact"

# curl, because python.org builds on macOS may lack root certificates
data = subprocess.run(["curl", "-sfL", URL], check=True, capture_output=True).stdout
print("sha256", hashlib.sha256(data).hexdigest())

with zipfile.ZipFile(io.BytesIO(data)) as archive:
    for name in FILES:  # read only the files we expect, never extractall
        path = TARGET / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(archive.read("scifact/" + name))
        print("wrote", path)
