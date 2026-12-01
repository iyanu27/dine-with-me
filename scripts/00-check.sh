#!/usr/bin/env bash
# Check tools and which Azure subscription you're about to spend money in.
source "$(dirname "$0")/lib.sh"

missing=0
for tool in az terraform kubectl helm docker jq git gh; do
  if command -v "$tool" >/dev/null 2>&1; then ok "$tool"; else warn "$tool missing"; missing=1; fi
done
if [[ $missing == 1 ]]; then
  echo
  echo "Install with: brew install azure-cli terraform kubectl helm jq gh && brew install --cask docker"
  exit 1
fi

docker buildx version >/dev/null 2>&1 || die "docker buildx missing (needed to build amd64 images)"
az account show >/dev/null 2>&1 || die "not logged in to Azure: run 'az login'"

echo
log "Azure subscription that will be billed:"
az account show --query "{name:name, id:id, user:user.name}" -o table
echo
warn "Make sure this is YOUR personal subscription, not an employer's or client's."
warn "Switch with: az account set --subscription <name-or-id>"
