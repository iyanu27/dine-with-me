#!/usr/bin/env bash
# Hand both environments to Argo CD. From here on, Git is the only way to deploy.
source "$(dirname "$0")/lib.sh"
require kubectl git

if git -C "$REPO_ROOT" grep -qE 'API_IDENTITY_CLIENT_ID|ACR_LOGIN_SERVER|GATEWAY_IP' -- k8s; then
  die "k8s/ still has placeholders: run 'make configure', then commit and push"
fi
if [[ -n "$(git -C "$REPO_ROOT" status --porcelain -- k8s)" ]]; then
  die "k8s/ has uncommitted changes: Argo CD only sees what's pushed to GitHub. Commit and push first."
fi

kubectl apply -f "$REPO_ROOT/argocd/"
ok "Argo CD now owns dine-stage and dine-prod. Watch them: make urls"
