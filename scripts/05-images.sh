#!/usr/bin/env bash
# Build the first images (v0.1.0) and push them to ACR. After this, CI builds every image.
# --platform linux/amd64: your Mac is arm64, AKS nodes are amd64.
source "$(dirname "$0")/lib.sh"
require az docker terraform

TAG="${1:-v0.1.0}"
ACR=$(tf_out acr_login_server)
az acr login -n "$(tf_out acr_name)"

for app in api customer kitchen; do
  dir="$REPO_ROOT/apps/api"
  [[ $app != api ]] && dir="$REPO_ROOT/apps/web-$app"
  log "Building $ACR/dine-$app:$TAG (linux/amd64)"
  docker buildx build --platform linux/amd64 -t "$ACR/dine-$app:$TAG" --push "$dir"
done
ok "Images pushed. Next: make apps"
