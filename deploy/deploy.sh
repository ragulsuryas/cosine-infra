#!/usr/bin/env bash
# Deploys to Cloud Run. Safe to run again. Keys are read from infra/.env and stored as secrets.
set -euo pipefail
cd "$(dirname "$0")/../.."   # the folder that holds the four repos

PROJECT=${PROJECT:?set PROJECT to your Google Cloud project id}
REGION=${REGION:-asia-southeast1}
REGISTRY=$REGION-docker.pkg.dev/$PROJECT/cosine
set -a; source infra/.env; set +a

gc() { gcloud --project "$PROJECT" --quiet "$@"; }
account() { echo "$1@$PROJECT.iam.gserviceaccount.com"; }

gc services enable run.googleapis.com artifactregistry.googleapis.com secretmanager.googleapis.com iam.googleapis.com
gc artifacts repositories describe cosine --location "$REGION" >/dev/null 2>&1 ||
  gc artifacts repositories create cosine --repository-format docker --location "$REGION"
gcloud auth configure-docker "$REGION-docker.pkg.dev" --quiet

docker build --platform linux/amd64 -t "$REGISTRY/model" embedding-service
docker build --platform linux/amd64 -t "$REGISTRY/api" -f infra/deploy/api.Dockerfile .
docker push "$REGISTRY/model"
docker push "$REGISTRY/api"

# each service gets its own identity, which can read only its own key
for name in cosine-model cosine-api; do
  gc iam service-accounts describe "$(account $name)" >/dev/null 2>&1 || gc iam service-accounts create $name
done
sleep 20   # a new account takes a moment to be usable

secret() { # name, value, who may read it
  gc secrets describe "$1" >/dev/null 2>&1 || printf %s "$2" | gc secrets create "$1" --data-file=-
  gc secrets add-iam-policy-binding "$1" --member "serviceAccount:$(account $3)" \
    --role roles/secretmanager.secretAccessor >/dev/null
}
secret cosine-llm-key "$LLM_API_KEY" cosine-model
secret cosine-qdrant-key "$QDRANT_CLOUD_API_KEY" cosine-api

# one instance at most, so costs stay bounded and the in-memory limits mean something
common=(--region "$REGION" --cpu 1 --min-instances 0 --max-instances 1 --cpu-boost)

gc run deploy cosine-model "${common[@]}" --image "$REGISTRY/model" --memory 2Gi --port 8000 \
  --service-account "$(account cosine-model)" --no-allow-unauthenticated \
  --set-secrets LLM_API_KEY=cosine-llm-key:latest
gc run services add-iam-policy-binding cosine-model --region "$REGION" \
  --member "serviceAccount:$(account cosine-api)" --role roles/run.invoker >/dev/null
MODEL_URL=$(gc run services describe cosine-model --region "$REGION" --format 'value(status.url)')

gc run deploy cosine "${common[@]}" --image "$REGISTRY/api" --memory 1Gi \
  --service-account "$(account cosine-api)" --allow-unauthenticated \
  --set-env-vars "EMBED_URL=$MODEL_URL,SERVICE_AUTH=true,TRUST_FORWARDED=true,READ_TIMEOUT=60s,QDRANT_URL=$QDRANT_CLOUD_URL" \
  --set-secrets QDRANT_API_KEY=cosine-qdrant-key:latest

gc run services describe cosine --region "$REGION" --format 'value(status.url)'
