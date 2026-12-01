#!/usr/bin/env bash
# Write your Azure IDs and gateway IP into the manifests, and give GitHub Actions
# the IDs it needs to log in to Azure. None of these values are secrets.
# Safe to re-run: it replaces whatever value is there now.
source "$(dirname "$0")/lib.sh"
require terraform kubectl

CLIENT_ID=$(tf_out api_identity_client_id)
KEY_VAULT=$(tf_out key_vault_name)
TENANT=$(tf_out tenant_id)
ACR=$(tf_out acr_login_server)
IP=$(kubectl get gateway public -n gateway -o jsonpath='{.status.addresses[0].value}')
[[ -n "$IP" ]] || die "gateway has no IP yet: run 'make platform' first"

log "Filling k8s/ with your values"
sed -i.bak -E \
  -e "s|(azure.workload.identity/client-id:) .*|\1 $CLIENT_ID|" \
  -e "s|(clientID:) .*|\1 $CLIENT_ID|" \
  -e "s|(keyvaultName:) .*|\1 $KEY_VAULT|" \
  -e "s|(tenantId:) .*|\1 $TENANT|" \
  "$REPO_ROOT/k8s/base/api.yaml"
for env in stage prod; do
  f="$REPO_ROOT/k8s/overlays/$env/kustomization.yaml"
  sed -i.bak -E "s|(newName:) .*/(dine-[a-z]+)$|\1 $ACR/\2|" "$f"
done
sed -i.bak -E "s|(value:) .*\.nip\.io|\1 stage.$IP.nip.io|" "$REPO_ROOT/k8s/overlays/stage/kustomization.yaml"
sed -i.bak -E "s|(value:) .*\.nip\.io|\1 $IP.nip.io|" "$REPO_ROOT/k8s/overlays/prod/kustomization.yaml"
find "$REPO_ROOT/k8s" -name '*.bak' -delete
git -C "$REPO_ROOT" --no-pager diff --stat -- k8s

if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
  log "Setting GitHub Actions variables on $GITHUB_REPO"
  gh variable set AZURE_CLIENT_ID --repo "$GITHUB_REPO" --body "$(tf_out github_client_id)"
  gh variable set AZURE_TENANT_ID --repo "$GITHUB_REPO" --body "$TENANT"
  gh variable set AZURE_SUBSCRIPTION_ID --repo "$GITHUB_REPO" --body "$(tf_out subscription_id)"
  gh variable set ACR_NAME --repo "$GITHUB_REPO" --body "$(tf_out acr_name)"
  gh variable set ACR_LOGIN_SERVER --repo "$GITHUB_REPO" --body "$ACR"
else
  warn "gh not logged in: set these 5 repo variables in GitHub → Settings → Secrets and variables → Actions → Variables"
  echo "  AZURE_CLIENT_ID=$(tf_out github_client_id)"
  echo "  AZURE_TENANT_ID=$TENANT"
  echo "  AZURE_SUBSCRIPTION_ID=$(tf_out subscription_id)"
  echo "  ACR_NAME=$(tf_out acr_name)"
  echo "  ACR_LOGIN_SERVER=$ACR"
fi

echo
ok "Configured. Commit and push it, because Argo CD deploys what's in GitHub, not what's on your laptop:"
echo "  git add k8s && git commit -m 'chore: configure for my Azure environment' && git push"
echo "Then: make images"
